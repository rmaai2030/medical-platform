import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { AppModule, configureApp } from './app.module';
import { loadEnv } from './config/env';

async function bootstrap() {
  const env = loadEnv();
  const app = await NestFactory.create<NestExpressApplication>(AppModule.forRoot(env), { bufferLogs: false });
  app.set('trust proxy', 1);
  app.enableShutdownHooks();
  configureApp(app);

  if (env.nodeEnv !== 'production') {
    const doc = new DocumentBuilder()
      .setTitle('Medical Platform API')
      .setDescription('Phase 0: OTP login, accounts, patient profiles, reference lists')
      .setVersion('0.1.0')
      .addBearerAuth()
      .build();
    SwaggerModule.setup('docs', app, SwaggerModule.createDocument(app, doc));
  }

  await app.listen(env.port);
  Logger.log(`API listening on http://localhost:${env.port} (docs at /docs)`, 'Bootstrap');
}

bootstrap();
