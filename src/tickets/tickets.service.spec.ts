import { Test, TestingModule } from '@nestjs/testing';
import { TypeOrmModule } from '@nestjs/typeorm';
import { BadRequestException, NotFoundException } from '@nestjs/common';
import { TicketsService } from './tickets.service';
import { TicketsRepository } from './tickets.repository';
import { AuditService } from '../audit/audit.service';
import { Ticket } from './ticket.entity';
import { TicketComment } from './ticket-comment.entity';
import { AuditEntry } from '../audit/audit-entry.entity';

describe('TicketsService', () => {
  let moduleRef: TestingModule;
  let service: TicketsService;
  let audit: AuditService;
  let repo: TicketsRepository;

  beforeEach(async () => {
    moduleRef = await Test.createTestingModule({
      imports: [
        TypeOrmModule.forRoot({
          type: 'better-sqlite3',
          database: ':memory:',
          dropSchema: true,
          synchronize: true,
          entities: [Ticket, TicketComment, AuditEntry],
        }),
        TypeOrmModule.forFeature([Ticket, TicketComment, AuditEntry]),
      ],
      providers: [TicketsService, TicketsRepository, AuditService],
    }).compile();

    service = moduleRef.get(TicketsService);
    audit = moduleRef.get(AuditService);
    repo = moduleRef.get(TicketsRepository);
  });

  afterEach(async () => {
    await moduleRef.close();
  });

  const valid = {
    subject: 'Cannot log in',
    description: 'Password reset email never arrives',
    customerEmail: 'ani@example.am',
    priority: 'high',
  };

  describe('validation', () => {
    it('creates a valid ticket in status new', async () => {
      const ticket = await service.create('test', valid);
      expect(ticket.status).toBe('new');
      expect(ticket.priority).toBe('high');
      expect(ticket.resolvedAt).toBeNull();
    });

    it.each([
      [{ ...valid, subject: '  ' }, 'subject'],
      [{ ...valid, description: '' }, 'description'],
      [{ ...valid, customerEmail: 'not-an-email' }, 'customerEmail'],
      [{ ...valid, priority: 'critical' }, 'priority'],
    ])('rejects invalid input naming the field', async (input, field) => {
      await expect(service.create('test', input)).rejects.toThrow(
        expect.objectContaining({ message: expect.stringContaining(field) }),
      );
    });
  });

  describe('status machine', () => {
    it('walks the full happy path', async () => {
      const t = await service.create('test', valid);
      for (const to of ['open', 'in_progress', 'resolved', 'closed']) {
        await service.changeStatus('test', t.id, to);
      }
      const final = await service.findById(t.id);
      expect(final.status).toBe('closed');
      expect(final.resolvedAt).not.toBeNull();
    });

    it('supports the waiting_customer loop', async () => {
      const t = await service.create('test', valid);
      await service.changeStatus('test', t.id, 'open');
      await service.changeStatus('test', t.id, 'in_progress');
      await service.changeStatus('test', t.id, 'waiting_customer');
      await service.changeStatus('test', t.id, 'in_progress');
      expect((await service.findById(t.id)).status).toBe('in_progress');
    });

    it('rejects new → resolved (no skipping)', async () => {
      const t = await service.create('test', valid);
      await expect(
        service.changeStatus('test', t.id, 'resolved'),
      ).rejects.toThrow(BadRequestException);
    });

    it('rejects reopening a closed ticket', async () => {
      const t = await service.create('test', valid);
      for (const to of ['open', 'in_progress', 'resolved', 'closed']) {
        await service.changeStatus('test', t.id, to);
      }
      await expect(service.changeStatus('test', t.id, 'open')).rejects.toThrow(
        BadRequestException,
      );
    });

    it('names the allowed next states in the error', async () => {
      const t = await service.create('test', valid);
      await expect(service.changeStatus('test', t.id, 'closed')).rejects.toThrow(
        expect.objectContaining({ message: expect.stringContaining('open') }),
      );
    });
  });

  describe('reopen', () => {
    const toResolved = async () => {
      const t = await service.create('test', valid);
      for (const to of ['open', 'in_progress', 'resolved']) {
        await service.changeStatus('test', t.id, to);
      }
      return t;
    };

    const ageResolvedAt = async (id: string, days: number) => {
      const ticket = await repo.findById(id);
      ticket!.resolvedAt = new Date(
        Date.now() - days * 24 * 60 * 60 * 1000,
      ).toISOString();
      await repo.save(ticket!);
    };

    it('reopens a resolved ticket into the reopened status', async () => {
      const t = await toResolved();
      const reopened = await service.reopen('agent-1', t.id);
      expect(reopened.status).toBe('reopened');
      expect(reopened.resolvedAt).toBeNull();
      expect(reopened.reopenCount).toBe(1);
    });

    it('allows a reopened ticket to be worked and resolved again', async () => {
      const t = await toResolved();
      await service.reopen('agent-1', t.id);
      await service.changeStatus('test', t.id, 'in_progress');
      await service.changeStatus('test', t.id, 'resolved');
      expect((await service.findById(t.id)).status).toBe('resolved');
    });

    it('increments reopenCount across multiple reopens', async () => {
      const t = await toResolved();
      await service.reopen('agent-1', t.id);
      await service.changeStatus('test', t.id, 'in_progress');
      await service.changeStatus('test', t.id, 'resolved');
      const twice = await service.reopen('agent-1', t.id);
      expect(twice.reopenCount).toBe(2);
    });

    it('rejects reopening a closed ticket', async () => {
      const t = await toResolved();
      await service.changeStatus('test', t.id, 'closed');
      await expect(service.reopen('agent-1', t.id)).rejects.toThrow(
        BadRequestException,
      );
    });

    it('reopens within the 7-day window', async () => {
      const t = await toResolved();
      await ageResolvedAt(t.id, 6);
      const reopened = await service.reopen('agent-1', t.id);
      expect(reopened.status).toBe('reopened');
    });

    it('rejects reopening after the 7-day window', async () => {
      const t = await toResolved();
      await ageResolvedAt(t.id, 8);
      await expect(service.reopen('agent-1', t.id)).rejects.toThrow(
        expect.objectContaining({ message: expect.stringContaining('window') }),
      );
    });

    it('records a ticket.reopened audit entry with the count', async () => {
      const t = await toResolved();
      await service.reopen('agent-1', t.id);
      const entries = await audit.list(t.id);
      const last = entries[entries.length - 1];
      expect(last.action).toBe('ticket.reopened');
      expect(last.actor).toBe('agent-1');
      expect(last.details).toEqual({ reopenCount: 1 });
    });
  });

  describe('comments', () => {
    it('adds public and internal comments in order', async () => {
      const t = await service.create('test', valid);
      await service.addComment('agent-1', t.id, {
        author: 'agent-1',
        body: 'Looking into it',
        internal: true,
      });
      await service.addComment('ani', t.id, {
        author: 'ani',
        body: 'Any update?',
        internal: false,
      });
      const ticket = await service.findById(t.id);
      expect(ticket.comments).toHaveLength(2);
      expect(ticket.comments[0].internal).toBe(true);
      expect(ticket.comments[1].author).toBe('ani');
    });

    it('rejects empty bodies', async () => {
      const t = await service.create('test', valid);
      await expect(
        service.addComment('x', t.id, { author: 'x', body: ' ' }),
      ).rejects.toThrow(BadRequestException);
    });
  });

  describe('audit trail', () => {
    it('records creation, status changes, and comments with actors', async () => {
      const t = await service.create('narek', valid);
      await service.changeStatus('narek', t.id, 'open');
      await service.addComment('agent-1', t.id, { author: 'agent-1', body: 'hi' });

      const entries = await audit.list(t.id);
      expect(entries.map((e) => e.action)).toEqual([
        'ticket.created',
        'ticket.status_changed',
        'ticket.commented',
      ]);
      expect(entries[0].actor).toBe('narek');
      expect(entries[1].details).toEqual({ from: 'new', to: 'open' });
      expect(entries[2].actor).toBe('agent-1');
    });
  });

  it('404s on unknown tickets', async () => {
    await expect(service.findById('tkt_missing')).rejects.toThrow(
      NotFoundException,
    );
  });
});
