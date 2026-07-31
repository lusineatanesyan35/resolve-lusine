import { Injectable } from '@nestjs/common';
import { readFileSync } from 'fs';
import { join } from 'path';

@Injectable()
export class HealthService {
  private readonly pkg = JSON.parse(
    readFileSync(join(process.cwd(), 'package.json'), 'utf8'),
  ) as { name: string; version: string };

  health() {
    return {
      service: this.pkg.name,
      version: this.pkg.version,
      uptimeSeconds: Math.floor(process.uptime()),
    };
  }
}
