const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const admin = require('firebase-admin');

function escapeHtml(str) {
  if (str === null || str === undefined) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#039;');
}

function detectRegistrationMethod(userId, userData) {
  const uid = String(userId || '');
  const data = userData || {};
  if (
    uid.startsWith('telegram_') ||
    data.isTelegramVerified === true ||
    (typeof data.telegram_username === 'string' && data.telegram_username.trim().length > 0)
  ) {
    return 'Telegram';
  }
  return 'Email / Google';
}

function resolveDisplayName(userData) {
  const data = userData || {};
  const raw = data.name || data.displayName || data.userName || '';
  const trimmed = String(raw).trim();
  return trimmed.length > 0 ? trimmed : 'Без имени';
}

function resolvePhone(userData, contactData) {
  const data = userData || {};
  const contact = contactData || {};
  const raw = contact.phone || data.verified_phone || data.phone || '';
  return String(raw).trim();
}

function resolveEmail(userData, contactData) {
  const data = userData || {};
  const contact = contactData || {};
  const raw = contact.email || data.email || '';
  return String(raw).trim();
}

function buildNewUserTelegramMessage({
  userId,
  userData,
  contactData = {},
  totalUsers = null,
  timeStr = '',
}) {
  const data = userData || {};
  const name = resolveDisplayName(data);
  const method = detectRegistrationMethod(userId, data);
  const tgUsername = typeof data.telegram_username === 'string' ? data.telegram_username.trim() : '';
  const methodLine = tgUsername
    ? `${method} (@${escapeHtml(tgUsername.replace(/^@/, ''))})`
    : method;
  const phone = resolvePhone(data, contactData);
  const email = resolveEmail(data, contactData);
  const city = typeof data.location === 'string' ? data.location.trim() : '';

  const lines = [
    '🆕 <b>Новый пользователь в IQ-Market!</b>',
    '',
    `👤 <b>Имя:</b> <b>${escapeHtml(name)}</b>`,
    `🔐 <b>Вход:</b> <code>${methodLine}</code>`,
  ];

  if (phone) lines.push(`📞 <b>Телефон:</b> <code>${escapeHtml(phone)}</code>`);
  if (email) lines.push(`📧 <b>Email:</b> <code>${escapeHtml(email)}</code>`);
  if (city) lines.push(`📍 <b>Город:</b> ${escapeHtml(city)}`);
  lines.push(`🆔 <b>UID:</b> <code>${escapeHtml(userId)}</code>`);
  if (typeof totalUsers === 'number' && Number.isFinite(totalUsers)) {
    lines.push(`👥 <b>Всего пользователей:</b> <b>${totalUsers}</b>`);
  }
  if (timeStr) {
    lines.push(`📅 <b>Время (Almaty):</b> <code>${escapeHtml(timeStr)}</code>`);
  }

  return lines.join('\n');
}

function buildAdminPushPayload({ userId, userData, contactData = {} }) {
  const data = userData || {};
  const name = resolveDisplayName(data);
  const method = detectRegistrationMethod(userId, data);
  const phone = resolvePhone(data, contactData);
  const city = typeof data.location === 'string' ? data.location.trim() : '';

  const details = [method];
  if (phone) details.push(phone);
  if (city) details.push(city);

  return {
    title: 'Новый пользователь 👤',
    body: `${name} • ${details.join(' · ')}`,
    type: 'new_user',
    data: { userId: String(userId || '') },
  };
}

exports.onNewUserRegistered = onDocumentCreated('users/{userId}', async (event) => {
  const userData = event.data && event.data.data();
  const userId = event.params.userId;
  if (!userData || userData.accountType === 'admin') return;

  const db = admin.firestore();

  // Даём клиенту 1.5с на запись private/contact (телефон/email) сразу после создания users/{uid}
  await new Promise((r) => setTimeout(r, 1500));

  const [contactSnap, countSnap] = await Promise.all([
    db.collection('users').doc(userId).collection('private').doc('contact').get().catch(() => null),
    db.collection('users').count().get().catch(() => null),
  ]);

  const contactData = contactSnap && contactSnap.exists ? (contactSnap.data() || {}) : {};
  const totalUsers = countSnap ? countSnap.data().count : null;

  // Канал A: In-app уведомление + FCM Push (через триггер onNewNotification) всем админам
  try {
    const adminsSnap = await db.collection('users').where('accountType', '==', 'admin').get();
    const pushPayload = buildAdminPushPayload({ userId, userData, contactData });
    const writePromises = [];

    for (const adminDoc of adminsSnap.docs) {
      if (adminDoc.id === userId) continue;
      writePromises.push(
        db
          .collection('users')
          .doc(adminDoc.id)
          .collection('notifications')
          .add({
            title: pushPayload.title,
            body: pushPayload.body,
            timestamp: admin.firestore.FieldValue.serverTimestamp(),
            type: pushPayload.type,
            isRead: false,
            data: pushPayload.data,
          })
          .catch((e) => console.error(`[onNewUserRegistered] Admin notif write error (${adminDoc.id}):`, e))
      );
    }

    await Promise.all(writePromises);
    console.log(`[onNewUserRegistered] Notified ${writePromises.length} admin(s) for user ${userId}`);
  } catch (err) {
    console.error('[onNewUserRegistered] Admin push/in-app error:', err);
  }

  // Канал B: Уведомление в Telegram админу
  try {
    let adminChatId = process.env.ADMIN_CHAT || '';
    const settingsSnap = await db.collection('settings').doc('telegram').get().catch(() => null);
    if (settingsSnap && settingsSnap.exists && settingsSnap.data()?.adminChatId) {
      const idStr = String(settingsSnap.data().adminChatId).trim();
      if (idStr.length > 0) adminChatId = idStr;
    }

    if (!adminChatId) {
      console.warn('[onNewUserRegistered] No adminChatId resolved — skipping Telegram');
      return;
    }

    const timeStr = new Date().toLocaleString('ru-RU', { timeZone: 'Asia/Almaty' });
    const telegramText = buildNewUserTelegramMessage({
      userId,
      userData,
      contactData,
      totalUsers,
      timeStr,
    });

    const telegramBot = require('./telegram_bot');
    await telegramBot.tgSend(adminChatId, telegramText);
    console.log(`[onNewUserRegistered] Telegram sent for user ${userId}`);
  } catch (err) {
    console.error('[onNewUserRegistered] Telegram send error (fail-silent):', err);
  }
});

exports.escapeHtml = escapeHtml;
exports.detectRegistrationMethod = detectRegistrationMethod;
exports.buildNewUserTelegramMessage = buildNewUserTelegramMessage;
exports.buildAdminPushPayload = buildAdminPushPayload;
