import { Body, Controller, HttpCode, Module, Post, Req } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { ApiBearerAuth, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { IsOptional, IsString, Length, Matches, MaxLength } from 'class-validator';
import { APP_ENV, AppEnv } from '../config/env';
import { AppRequest, AuthUser, clientIp, CurrentUser, Public } from '../common/request';
import { AuthGuard } from './auth.guard';
import { AuthService } from './auth.service';

class RequestOtpDto {
  @ApiProperty({ example: '01012345678' })
  @IsString({ message: 'رقم الموبايل مطلوب' })
  @MaxLength(24)
  phone!: string;
}

class VerifyOtpDto {
  @ApiProperty({ example: '01012345678' })
  @IsString({ message: 'رقم الموبايل مطلوب' })
  @MaxLength(24)
  phone!: string;

  @ApiProperty({ example: '123456' })
  @IsString({ message: 'الرمز مطلوب' })
  @Length(6, 6, { message: 'الرمز 6 أرقام' })
  @Matches(/^\d{6}$/, { message: 'الرمز 6 أرقام' })
  code!: string;

  @ApiPropertyOptional({ example: 'Samsung A15' })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  deviceLabel?: string;
}

class RefreshDto {
  @ApiProperty()
  @IsString({ message: 'رمز التحديث مطلوب' })
  @MaxLength(200)
  refreshToken!: string;
}

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Public()
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @Post('otp/request')
  @HttpCode(200)
  requestOtp(@Body() dto: RequestOtpDto, @Req() req: AppRequest) {
    return this.auth.requestOtp(dto.phone, clientIp(req));
  }

  @Public()
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @Post('otp/verify')
  @HttpCode(200)
  verifyOtp(@Body() dto: VerifyOtpDto, @Req() req: AppRequest) {
    return this.auth.verifyOtp(dto.phone, dto.code, dto.deviceLabel, clientIp(req));
  }

  @Public()
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @Post('refresh')
  @HttpCode(200)
  refresh(@Body() dto: RefreshDto, @Req() req: AppRequest) {
    return this.auth.refresh(dto.refreshToken, clientIp(req));
  }

  @ApiBearerAuth()
  @Post('logout')
  @HttpCode(204)
  async logout(@CurrentUser() user: AuthUser) {
    await this.auth.logout(user.sessionId);
  }

  @ApiBearerAuth()
  @Post('logout-all')
  @HttpCode(204)
  async logoutAll(@CurrentUser() user: AuthUser) {
    await this.auth.logoutAll(user.id);
  }
}

@Module({
  imports: [
    JwtModule.registerAsync({
      global: true,
      inject: [APP_ENV],
      useFactory: (env: AppEnv) => ({ secret: env.jwtSecret, signOptions: { algorithm: 'HS256' }, verifyOptions: { algorithms: ['HS256'] } }),
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, AuthGuard],
  exports: [AuthService, AuthGuard],
})
export class AuthModule {}
