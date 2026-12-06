const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');

// db might already be initialized in index.js, but ensure it's accessible
const db = admin.firestore();

function escapeHtml(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#039;');
}

/**
 * Cloud Function to dynamically generate rich Open Graph and Twitter Card previews
 * for shared IQ-Market ads when crawled by WhatsApp, Telegram, Facebook, VK, etc.
 */
exports.adPreview = functions.https.onRequest(async (req, res) => {
  let adId = req.query.id;

  if (!adId) {
    const parts = (req.path || '').split('/').filter(Boolean);
    const adIdx = parts.indexOf('ad');
    if (adIdx !== -1 && adIdx + 1 < parts.length) {
      adId = parts[adIdx + 1];
    } else if (parts.length === 1 && parts[0] !== 'ad') {
      adId = parts[0];
    }
  }

  if (!adId || typeof adId !== 'string') {
    return res.redirect('/');
  }

  adId = adId.trim();

  try {
    const snap = await db.collection('ads').doc(adId).get();
    if (!snap.exists) {
      return res.status(404).send(`
        <!DOCTYPE html>
        <html lang="ru">
        <head><meta charset="utf-8"><title>Объявление не найдено — IQ-Market</title></head>
        <body style="font-family:sans-serif; text-align:center; padding:40px;">
          <h2>Объявление не найдено</h2>
          <p>Возможно, оно было снято с публикации или удалено.</p>
          <a href="/" style="color:#4A80F0; text-decoration:none; font-weight:700;">Перейти в IQ-Market</a>
        </body>
        </html>
      `);
    }

    const data = snap.data() || {};
    const title = data.title || 'Товар на IQ-Market';
    const priceNum = data.price || 0;
    const priceFormatted = priceNum > 0 ? `${Number(priceNum).toLocaleString('ru-RU')} ₸` : 'Договорная';
    const location = (data.location === 'Шонжы') ? 'Чунджа' : (data.location || 'Казахстан');
    const description = (data.description || '').replace(/\s+/g, ' ').trim();
    const shortDesc = description.length > 180 ? `${description.slice(0, 180)}...` : description;

    const images = Array.isArray(data.images) ? data.images : [];
    const firstImage = images.length > 0 ? images[0] : 'https://iq-market-3dc07.web.app/assets/logo.png';
    const userName = data.userName || 'Продавец';
    const userInitial = (userName[0] || 'U').toUpperCase();

    const fullTitle = `${title} — ${priceFormatted}`;
    const fullDesc = `${location} • ${shortDesc || 'Смотрите фото и подробности объявления в приложении IQ-Market'}`;
    const canonicalUrl = `https://iq-market-3dc07.web.app/ad?id=${encodeURIComponent(adId)}`;
    const appSchemeUrl = `iqmarket://ad?id=${encodeURIComponent(adId)}`;
    const playStoreUrl = 'https://play.google.com/store/apps/details?id=com.iqmarket.app';

    const html = `<!DOCTYPE html>
<html lang="ru">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${escapeHtml(fullTitle)} — IQ-Market</title>
  
  <!-- Open Graph / Social Sharing Meta Tags -->
  <meta property="og:type" content="website">
  <meta property="og:site_name" content="IQ-Market">
  <meta property="og:title" content="${escapeHtml(fullTitle)}">
  <meta property="og:description" content="${escapeHtml(fullDesc)}">
  <meta property="og:image" content="${escapeHtml(firstImage)}">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">
  <meta property="og:url" content="${escapeHtml(canonicalUrl)}">
  <meta name="theme-color" content="#4A80F0">

  <!-- Twitter Card -->
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="${escapeHtml(fullTitle)}">
  <meta name="twitter:description" content="${escapeHtml(fullDesc)}">
  <meta name="twitter:image" content="${escapeHtml(firstImage)}">

  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800;900&display=swap" rel="stylesheet">
  
  <style>
    :root {
      --primary: #4A80F0;
      --primary-dark: #3665cc;
      --bg: #F8FAFC;
      --card-bg: #FFFFFF;
      --text: #0F172A;
      --text-muted: #64748B;
      --border: #E2E8F0;
      --radius: 20px;
    }
    
    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
    }

    body {
      font-family: 'Inter', system-ui, -apple-system, sans-serif;
      background-color: var(--bg);
      color: var(--text);
      min-height: 100vh;
      display: flex;
      flex-direction: column;
      align-items: center;
      padding: 16px;
    }

    .header-bar {
      width: 100%;
      max-width: 520px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: 12px 4px 20px 4px;
    }

    .brand-logo {
      font-size: 24px;
      font-weight: 900;
      color: var(--primary);
      text-decoration: none;
      letter-spacing: -0.5px;
      display: flex;
      align-items: center;
      gap: 8px;
    }

    .card {
      width: 100%;
      max-width: 520px;
      background: var(--card-bg);
      border-radius: var(--radius);
      border: 1px solid var(--border);
      box-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.05), 0 8px 10px -6px rgba(0, 0, 0, 0.02);
      overflow: hidden;
      display: flex;
      flex-direction: column;
    }

    .image-container {
      width: 100%;
      height: 340px;
      background: #0F172A;
      position: relative;
      overflow: hidden;
      display: flex;
      align-items: center;
      justify-content: center;
    }

    .image-container img {
      width: 100%;
      height: 100%;
      object-fit: cover;
    }

    .badge-price {
      position: absolute;
      bottom: 16px;
      left: 16px;
      background: rgba(15, 23, 42, 0.85);
      backdrop-filter: blur(8px);
      color: #FFFFFF;
      padding: 8px 16px;
      border-radius: 12px;
      font-size: 20px;
      font-weight: 900;
      letter-spacing: -0.3px;
    }

    .badge-city {
      position: absolute;
      top: 16px;
      left: 16px;
      background: rgba(255, 255, 255, 0.9);
      backdrop-filter: blur(8px);
      color: #0F172A;
      padding: 6px 12px;
      border-radius: 8px;
      font-size: 13px;
      font-weight: 700;
    }

    .content {
      padding: 24px;
      display: flex;
      flex-direction: column;
      gap: 16px;
    }

    .ad-title {
      font-size: 20px;
      font-weight: 800;
      line-height: 1.3;
      color: var(--text);
    }

    .ad-desc {
      font-size: 14px;
      line-height: 1.6;
      color: var(--text-muted);
      white-space: pre-line;
      max-height: 140px;
      overflow-y: auto;
    }

    .seller-box {
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: 12px 16px;
      background: #F1F5F9;
      border-radius: 14px;
      margin-top: 4px;
    }

    .seller-info {
      display: flex;
      align-items: center;
      gap: 10px;
    }

    .seller-avatar {
      width: 36px;
      height: 36px;
      background: var(--primary);
      color: white;
      border-radius: 50%;
      display: flex;
      align-items: center;
      justify-content: center;
      font-weight: 800;
      font-size: 14px;
    }

    .seller-name {
      font-size: 14px;
      font-weight: 700;
      color: var(--text);
    }

    .action-container {
      margin-top: 8px;
      display: flex;
      flex-direction: column;
      gap: 10px;
    }

    .btn-open-app {
      background: var(--primary);
      color: white;
      text-decoration: none;
      padding: 16px;
      border-radius: 16px;
      font-size: 16px;
      font-weight: 800;
      text-align: center;
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      box-shadow: 0 4px 14px 0 rgba(74, 128, 240, 0.39);
      transition: background 0.2s, transform 0.1s;
    }

    .btn-open-app:hover {
      background: var(--primary-dark);
      transform: translateY(-1px);
    }

    .btn-play-store {
      background: #FFFFFF;
      color: var(--text);
      text-decoration: none;
      padding: 14px;
      border-radius: 16px;
      font-size: 14px;
      font-weight: 700;
      text-align: center;
      border: 1.5px solid var(--border);
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
    }

    .footer {
      margin-top: 32px;
      text-align: center;
      font-size: 12px;
      color: var(--text-muted);
    }
  </style>
</head>
<body>

  <div class="header-bar">
    <a href="/" class="brand-logo">
      <svg width="28" height="28" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
        <rect width="24" height="24" rx="6" fill="#4A80F0"/>
        <path d="M7 7H17V10H7V7Z" fill="white"/>
        <path d="M7 12H14V15H7V12Z" fill="white"/>
        <path d="M7 17H11V20H7V17Z" fill="white"/>
      </svg>
      IQ-Market
    </a>
  </div>

  <div class="card">
    <div class="image-container">
      <img src="${escapeHtml(firstImage)}" alt="${escapeHtml(title)}">
      <span class="badge-city">${escapeHtml(location)}</span>
      <span class="badge-price">${escapeHtml(priceFormatted)}</span>
    </div>

    <div class="content">
      <h1 class="ad-title">${escapeHtml(title)}</h1>
      <p class="ad-desc">${escapeHtml(description || 'Подробности и фото товара в приложении IQ-Market.')}</p>

      <div class="seller-box">
        <div class="seller-info">
          <div class="seller-avatar">${escapeHtml(userInitial)}</div>
          <div>
            <div class="seller-name">${escapeHtml(userName)}</div>
            <div style="font-size: 11px; color: var(--text-muted);">На IQ-Market</div>
          </div>
        </div>
      </div>

      <div class="action-container">
        <a href="${escapeHtml(appSchemeUrl)}" class="btn-open-app">
          🚀 Открыть в приложении
        </a>
        <a href="${escapeHtml(playStoreUrl)}" class="btn-play-store">
          📥 Установить IQ-Market на телефон
        </a>
      </div>
    </div>
  </div>

  <div class="footer">
    &copy; 2026 IQ-Market — Маркетплейс и сервис поездок
  </div>

  <script>
    // Попытка открыть приложение автоматически при переходе на мобильном устройстве
    (function() {
      if (/Android|iPhone|iPad|iPod/i.test(navigator.userAgent)) {
        setTimeout(function() {
          window.location.href = "${escapeHtml(appSchemeUrl)}";
        }, 300);
      }
    })();
  </script>
</body>
</html>`;

    res.set('Cache-Control', 'public, max-age=300, s-maxage=600');
    return res.status(200).send(html);
  } catch (error) {
    console.error('[adPreview] Internal error:', error);
    return res.status(500).send('Internal Server Error');
  }
});
