import { Test, TestingModule } from '@nestjs/testing';
import { readFileSync } from 'fs';
import { join } from 'path';
import { HealthService } from './health.service';

describe('HealthService', () => {
  let moduleRef: TestingModule;
  let service: HealthService;

  beforeEach(async () => {
    moduleRef = await Test.createTestingModule({
      providers: [HealthService],
    }).compile();

    service = moduleRef.get(HealthService);
  });

  afterEach(async () => {
    await moduleRef.close();
  });

  it('reports the service name and version from package.json', () => {
    const pkg = JSON.parse(
      readFileSync(join(process.cwd(), 'package.json'), 'utf8'),
    ) as { name: string; version: string };

    const result = service.health();
    expect(result.service).toBe(pkg.name);
    expect(result.version).toBe(pkg.version);
  });

  it('reports a non-negative integer uptime in seconds', () => {
    const { uptimeSeconds } = service.health();
    expect(Number.isInteger(uptimeSeconds)).toBe(true);
    expect(uptimeSeconds).toBeGreaterThanOrEqual(0);
  });
});
