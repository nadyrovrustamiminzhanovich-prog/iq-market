const { onDocumentCreated, onDocumentUpdated } = require('firebase-functions/v2/firestore');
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

function sectionLabel(sectionId) {
  switch (sectionId) {
    case 'cafe':
      return 'Еда';
    case 'medicine':
      return 'Медицина';
    case 'auto_services':
      return 'Автоуслуги';
    case 'masters':
      return 'Мастера';
    case 'emergency':
      return 'Справочник';
    case 'hot_springs':
      return 'Базы отдыха';
    case 'hotels':
      return 'Гостиницы';
    case 'flowers':
      return 'Цветы и подарки';
    default:
      return String(sectionId || 'Справочник');
  }
}

function deliveryLabel(type) {
  switch (type) {
    case 'courier':
      return 'Через курьера';
    case 'free':
      return 'Бесплатная доставка';
    default:
      return '';
  }
}

function formatPrice(rawPrice) {
  const num = Number(rawPrice);
  if (!Number.isFinite(num) || num <= 0) return 'Договорная';
  return `${Math.round(num).toLocaleString('ru-RU')} ₸`;
}

function formatStatusLabel(status) {
  switch (status) {
    case 'pending':
      return 'На модерации';
    case 'active':
      return 'Опубликовано';
    case 'approved':
      return 'Одобрено';
    case 'rejected':
      return 'Отклонено';
    default:
      return String(status || '');
  }
}

async function resolveAdminChatId(db) {
  let adminChatId = process.env.ADMIN_CHAT || '';
  try {
    const settingsSnap = await db.collection('settings').doc('telegram').get();
    if (settingsSnap && settingsSnap.exists && settingsSnap.data()?.adminChatId) {
      const idStr = String(settingsSnap.data().adminChatId).trim();
      if (idStr.length > 0) adminChatId = idStr;
    }
  } catch (err) {
    console.error('[content_notify] Failed to read settings/telegram:', err);
  }
  return adminChatId;
}

async function notifyAdminsInApp(db, { authorId, title, body, type, data }) {
  try {
    const adminsSnap = await db.collection('users').where('accountType', '==', 'admin').get();
    const writePromises = [];

    for (const adminDoc of adminsSnap.docs) {
      if (authorId && adminDoc.id === authorId) continue;
      writePromises.push(
        db
          .collection('users')
          .doc(adminDoc.id)
          .collection('notifications')
          .add({
            title,
            body,
            timestamp: admin.firestore.FieldValue.serverTimestamp(),
            type,
            isRead: false,
            data: data || {},
          })
          .catch((e) => console.error(`[content_notify] Admin notif write error (${adminDoc.id}):`, e))
      );
    }

    await Promise.all(writePromises);
    console.log(`[content_notify] Notified ${writePromises.length} admin(s) (${type})`);
  } catch (err) {
    console.error(`[content_notify] Admin push/in-app error (${type}):`, err);
  }
}

function collectDirectoryPhotos(item) {
  const result = [];
  const seen = new Set();
  const pushUrl = (raw) => {
    const url = typeof raw === 'string' ? raw.trim() : '';
    if ((url.startsWith('http://') || url.startsWith('https://')) && !seen.has(url)) {
      seen.add(url);
      result.push(url);
    }
  };
  if (Array.isArray(item.photos)) {
    for (const p of item.photos) {
      pushUrl(p);
      if (result.length >= 10) return result;
    }
  }
  if (Array.isArray(item.menuItems)) {
    for (const m of item.menuItems) {
      if (m && m.photoUrl) pushUrl(m.photoUrl);
      if (result.length >= 10) return result;
    }
  }
  return result;
}

function buildNewAdTelegramMessage({ adId, ad, timeStr }) {
  const title = String(ad.title || 'Без названия').trim();
  const priceText = formatPrice(ad.price);
  const category = String(ad.category || '').trim();
  const location = String(ad.location || '').trim();
  const statusText = formatStatusLabel(ad.status || 'active');
  const userName = String(ad.userName || 'Пользователь').trim();
  const userPhone = String(ad.userPhone || '').trim();
  const imagesCount = Array.isArray(ad.images) ? ad.images.length : 0;

  const header = ad.status === 'pending'
    ? '📦 <b>Новое объявление (на модерации)!</b>'
    : '🆕 <b>Новое объявление в IQ-Market!</b>';

  const lines = [
    header,
    '',
    `📌 <b>Название:</b> <b>${escapeHtml(title)}</b>`,
    `💰 <b>Цена:</b> <code>${escapeHtml(priceText)}</code>`,
  ];

  if (category) lines.push(`🗂 <b>Категория:</b> ${escapeHtml(category)}`);
  if (location) lines.push(`📍 <b>Город:</b> ${escapeHtml(location)}`);
  lines.push(`📊 <b>Статус:</b> ${escapeHtml(statusText)}`);
  lines.push(`👤 <b>Автор:</b> ${escapeHtml(userName)}`);
  if (userPhone) lines.push(`📞 <b>Телефон:</b> <code>${escapeHtml(userPhone)}</code>`);
  lines.push(`🖼 <b>Фото:</b> ${imagesCount} шт.`);
  lines.push(`🆔 <b>ID:</b> <code>${escapeHtml(adId)}</code>`);
  if (timeStr) lines.push(`📅 <b>Время (Almaty):</b> <code>${escapeHtml(timeStr)}</code>`);

  return lines.join('\n');
}

function detectDirectoryChanges(before, after) {
  if (!before) return [];
  const changes = [];
  if (before.title !== after.title) changes.push('Название');
  if (before.section !== after.section || before.subCategory !== after.subCategory) {
    changes.push('Категория');
  }
  if (before.phone !== after.phone || before.whatsapp !== after.whatsapp) {
    changes.push('Телефон / WhatsApp');
  }
  if (before.city !== after.city || before.address !== after.address) {
    changes.push('Адрес');
  }
  if (before.workingHours !== after.workingHours || before.is24Hours !== after.is24Hours) {
    changes.push('График');
  }
  if (before.deliveryType !== after.deliveryType) changes.push('Доставка');
  if (before.description !== after.description) changes.push('Описание');
  if (JSON.stringify(before.tags || []) !== JSON.stringify(after.tags || [])) {
    changes.push('Особенности');
  }
  if (JSON.stringify(before.paymentMethods || []) !== JSON.stringify(after.paymentMethods || [])) {
    changes.push('Способы оплаты');
  }
  if (before.twoGisUrl !== after.twoGisUrl ||
      before.instagramUrl !== after.instagramUrl ||
      before.tiktokUrl !== after.tiktokUrl) {
    changes.push('Ссылки / соцсети');
  }
  if (JSON.stringify(before.photos || []) !== JSON.stringify(after.photos || [])) {
    changes.push('Фото');
  }
  if (JSON.stringify(before.menuItems || []) !== JSON.stringify(after.menuItems || [])) {
    changes.push('Меню');
  }
  if (before.allowChat !== after.allowChat) changes.push('Чат');
  return changes;
}

function buildNewDirectoryTelegramMessage({ itemId, item, timeStr, isEdit = false, changes = [] }) {
  const title = String(item.title || 'Без названия').trim();
  const section = sectionLabel(item.section);
  const sub = String(item.subCategory || '').trim();
  const city = String(item.city || '').trim();
  const address = String(item.address || '').trim();
  const phone = String(item.phone || '').trim();
  const whatsapp = String(item.whatsapp || '').trim();
  const delivery = deliveryLabel(item.deliveryType);
  const statusText = formatStatusLabel(item.status || 'pending');
  const authorName = String(item.authorName || 'Пользователь').trim();
  const photosCount = Array.isArray(item.photos) ? item.photos.length : 0;
  const menuCount = Array.isArray(item.menuItems) ? item.menuItems.length : 0;

  const header = isEdit
    ? '✏️ <b>Карточка Справочника изменена (на модерации)!</b>'
    : (item.status === 'pending'
      ? '📒 <b>Новая заявка в Справочник (на модерации)!</b>'
      : '📒 <b>Добавлена карточка в Справочник!</b>');

  const lines = [
    header,
    '',
    `📂 <b>Раздел:</b> ${escapeHtml(section)}`,
  ];

  if (sub) lines.push(`🏷 <b>Подкатегория:</b> ${escapeHtml(sub)}`);
  lines.push(`📌 <b>Название:</b> <b>${escapeHtml(title)}</b>`);
  if (isEdit && Array.isArray(changes) && changes.length > 0) {
    lines.push(`📝 <b>Изменено:</b> ${escapeHtml(changes.join(', '))}`);
  }

  const locParts = [city, address].filter(Boolean);
  if (locParts.length > 0) lines.push(`📍 <b>Адрес:</b> ${escapeHtml(locParts.join(', '))}`);
  const extraPhones = Array.isArray(item.extraPhones)
    ? item.extraPhones.map((p) => String(p || '').trim()).filter(Boolean)
    : [];
  const allPhones = [phone, ...extraPhones.filter((p) => p !== phone)].filter(Boolean);
  if (allPhones.length > 0) {
    lines.push(`📞 <b>Телефон:</b> ${allPhones.map((p) => `<code>${escapeHtml(p)}</code>`).join(', ')}`);
  }
  if (whatsapp && whatsapp !== phone) lines.push(`💬 <b>WhatsApp:</b> <code>${escapeHtml(whatsapp)}</code>`);
  if (delivery) lines.push(`🚚 <b>Доставка:</b> ${escapeHtml(delivery)}`);
  const payments = Array.isArray(item.paymentMethods) ? item.paymentMethods.filter(Boolean) : [];
  if (payments.length > 0) lines.push(`💳 <b>Оплата:</b> ${escapeHtml(payments.join(', '))}`);
  lines.push(`📊 <b>Статус:</b> ${escapeHtml(statusText)}`);
  lines.push(`👤 <b>Автор:</b> ${escapeHtml(authorName)}`);
  lines.push(`🖼 <b>Фото / Меню:</b> ${photosCount} фото${menuCount > 0 ? ` • ${menuCount} блюд` : ''}`);
  lines.push(`🆔 <b>ID:</b> <code>${escapeHtml(itemId)}</code>`);
  if (timeStr) lines.push(`📅 <b>Время (Almaty):</b> <code>${escapeHtml(timeStr)}</code>`);

  return lines.join('\n');
}

exports.onNewAdCreated = onDocumentCreated('ads/{adId}', async (event) => {
  const ad = event.data && event.data.data();
  const adId = event.params.adId;
  if (!ad) return;

  const db = admin.firestore();
  const title = String(ad.title || 'Без названия').trim();
  const priceText = formatPrice(ad.price);
  const category = String(ad.category || '').trim();
  const location = String(ad.location || '').trim();

  const bodyParts = [`${title} • ${priceText}`];
  if (category) bodyParts.push(category);
  if (location) bodyParts.push(location);

  await notifyAdminsInApp(db, {
    authorId: String(ad.userId || ''),
    title: ad.status === 'pending' ? '📦 Объявление на модерации' : '🆕 Новое объявление',
    body: bodyParts.join(' · '),
    type: 'new_ad',
    data: {
      adId: String(adId || ''),
      status: String(ad.status || ''),
    },
  });

  try {
    const adminChatId = await resolveAdminChatId(db);
    if (!adminChatId) {
      console.warn('[onNewAdCreated] No adminChatId resolved — skipping Telegram');
      return;
    }

    const timeStr = new Date().toLocaleString('ru-RU', { timeZone: 'Asia/Almaty' });
    const telegramText = buildNewAdTelegramMessage({ adId, ad, timeStr });
    const telegramBot = require('./telegram_bot');
    const adPhotos = Array.isArray(ad.images) ? ad.images : [];
    const adKeyboard = ad.status === 'pending'
      ? [[
          { text: '✅ Одобрить', callback_data: `approve_ad|${adId}` },
          { text: '❌ Отклонить', callback_data: `reject_ad|${adId}` },
        ]]
      : [[
          { text: '❌ Отклонить (Снять с публикации)', callback_data: `reject_ad|${adId}` },
        ]];
    await telegramBot.tgSendWithPhotos(adminChatId, telegramText, adPhotos, {
      reply_markup: { inline_keyboard: adKeyboard },
    });
    console.log(`[onNewAdCreated] Telegram sent for ad ${adId} (photos=${adPhotos.length})`);
  } catch (err) {
    console.error('[onNewAdCreated] Telegram send error (fail-silent):', err);
  }
});

exports.onNewDirectoryItemCreated = onDocumentCreated('directory_items/{itemId}', async (event) => {
  const item = event.data && event.data.data();
  const itemId = event.params.itemId;
  if (!item) return;

  const db = admin.firestore();
  const title = String(item.title || 'Без названия').trim();
  const section = sectionLabel(item.section);
  const sub = String(item.subCategory || '').trim();
  const city = String(item.city || '').trim();

  const detail = [section + (sub ? ` / ${sub}` : ''), city].filter(Boolean).join(' · ');

  await notifyAdminsInApp(db, {
    authorId: String(item.authorId || ''),
    title: item.status === 'pending' ? '📒 Справочник: новая заявка' : '📒 Справочник: новая карточка',
    body: `${title} • ${detail}`,
    type: 'new_directory_item',
    data: {
      itemId: String(itemId || ''),
      section: String(item.section || ''),
      status: String(item.status || ''),
    },
  });

  try {
    const adminChatId = await resolveAdminChatId(db);
    if (!adminChatId) {
      console.warn('[onNewDirectoryItemCreated] No adminChatId resolved — skipping Telegram');
      return;
    }

    const timeStr = new Date().toLocaleString('ru-RU', { timeZone: 'Asia/Almaty' });
    const telegramText = buildNewDirectoryTelegramMessage({ itemId, item, timeStr });
    const telegramBot = require('./telegram_bot');
    const photos = collectDirectoryPhotos(item);
    const dirKeyboard = item.status === 'pending'
      ? [[
          { text: '✅ Одобрить', callback_data: `approve_dir|${itemId}` },
          { text: '❌ Отклонить', callback_data: `reject_dir|${itemId}` },
        ]]
      : [[
          { text: '❌ Отклонить (Снять с публикации)', callback_data: `reject_dir|${itemId}` },
        ]];
    await telegramBot.tgSendWithPhotos(adminChatId, telegramText, photos, {
      reply_markup: { inline_keyboard: dirKeyboard },
    });
    console.log(`[onNewDirectoryItemCreated] Telegram sent for directory item ${itemId} (photos=${photos.length})`);
  } catch (err) {
    console.error('[onNewDirectoryItemCreated] Telegram send error (fail-silent):', err);
  }
});

exports.onDirectoryItemUpdated = onDocumentUpdated('directory_items/{itemId}', async (event) => {
  const before = event.data && event.data.before ? event.data.before.data() : null;
  const after = event.data && event.data.after ? event.data.after.data() : null;
  const itemId = event.params.itemId;
  if (!after || after.status !== 'pending') return;

  const changes = detectDirectoryChanges(before, after);
  const changedMeaningfully = !before || before.status !== 'pending' || changes.length > 0;
  if (!changedMeaningfully) return;

  const db = admin.firestore();
  const title = String(after.title || 'Без названия').trim();
  const section = sectionLabel(after.section);
  const sub = String(after.subCategory || '').trim();
  const city = String(after.city || '').trim();
  const detail = [
    section + (sub ? ` / ${sub}` : ''),
    changes.length > 0 ? changes.join(', ') : city,
  ].filter(Boolean).join(' · ');

  await notifyAdminsInApp(db, {
    authorId: String(after.authorId || ''),
    title: '✏️ Справочник: карточка изменена',
    body: `${title} • ${detail}`,
    type: 'edited_directory_item',
    data: {
      itemId: String(itemId || ''),
      section: String(after.section || ''),
      status: 'pending',
    },
  });

  try {
    const adminChatId = await resolveAdminChatId(db);
    if (!adminChatId) return;

    const timeStr = new Date().toLocaleString('ru-RU', { timeZone: 'Asia/Almaty' });
    const telegramText = buildNewDirectoryTelegramMessage({
      itemId,
      item: after,
      timeStr,
      isEdit: true,
      changes,
    });
    const telegramBot = require('./telegram_bot');
    const photos = collectDirectoryPhotos(after);
    const dirKeyboard = [[
      { text: '✅ Одобрить', callback_data: `approve_dir|${itemId}` },
      { text: '❌ Отклонить', callback_data: `reject_dir|${itemId}` },
    ]];
    await telegramBot.tgSendWithPhotos(adminChatId, telegramText, photos, {
      reply_markup: { inline_keyboard: dirKeyboard },
    });
    console.log(`[onDirectoryItemUpdated] Telegram sent for directory item ${itemId} (photos=${photos.length})`);
  } catch (err) {
    console.error('[onDirectoryItemUpdated] Telegram send error (fail-silent):', err);
  }
});
