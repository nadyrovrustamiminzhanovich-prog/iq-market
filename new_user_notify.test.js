const {
  escapeHtml,
  detectRegistrationMethod,
  buildNewUserTelegramMessage,
  buildAdminPushPayload,
} = require('./functions/new_user_notify');

describe('new_user_notify helpers', () => {
  test('detectRegistrationMethod distinguishes Telegram and Email/Google', () => {
    expect(detectRegistrationMethod('telegram_12345', {})).toBe('Telegram');
    expect(detectRegistrationMethod('uid_1', { isTelegramVerified: true })).toBe('Telegram');
    expect(detectRegistrationMethod('uid_2', { telegram_username: 'alisher' })).toBe('Telegram');
    expect(detectRegistrationMethod('abcUID999', {})).toBe('Email / Google');
  });

  test('buildNewUserTelegramMessage includes fields, total count, and escapes HTML', () => {
    const msg = buildNewUserTelegramMessage({
      userId: 'telegram_777',
      userData: {
        name: 'Алишер <script>alert(1)</script>',
        telegram_username: '@alisher_kz',
        location: 'Чунджа',
      },
      contactData: {
        phone: '+77011234567',
        email: 'user@example.com',
      },
      totalUsers: 142,
      timeStr: '12.12.2026, 18:35:00',
    });

    expect(msg).toContain('Новый пользователь в IQ-Market!');
    expect(msg).toContain('Алишер &lt;script&gt;alert(1)&lt;/script&gt;');
    expect(msg).not.toContain('<script>alert(1)</script>');
    expect(msg).toContain('Telegram (@alisher_kz)');
    expect(msg).toContain('+77011234567');
    expect(msg).toContain('user@example.com');
    expect(msg).toContain('Чунджа');
    expect(msg).toContain('142');
    expect(msg).toContain('12.12.2026, 18:35:00');
  });

  test('buildAdminPushPayload produces type new_user without senderId', () => {
    const payload = buildAdminPushPayload({
      userId: 'u_999',
      userData: { name: 'Дильшат', location: 'Чунджа' },
      contactData: { phone: '+77001112233' },
    });

    expect(payload.title).toBe('Новый пользователь 👤');
    expect(payload.body).toContain('Дильшат');
    expect(payload.body).toContain('Email / Google');
    expect(payload.body).toContain('+77001112233');
    expect(payload.body).toContain('Чунджа');
    expect(payload.type).toBe('new_user');
    expect(payload.data).toEqual({ userId: 'u_999' });
    expect(payload.data.senderId).toBeUndefined();
  });

  test('escapeHtml handles special characters cleanly', () => {
    expect(escapeHtml(`A & B <tag> "q" 's'`)).toBe('A &amp; B &lt;tag&gt; &quot;q&quot; &#039;s&#039;');
  });
});
