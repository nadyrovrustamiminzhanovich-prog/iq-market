const {
  isValidAdId,
  isImageProxyRequest,
  extractAdId,
  formatPriceForPreview,
  isJpegBuffer,
  buildAndroidIntentUrl,
  buildAdPreviewHtml,
} = require('./functions/ad_preview');

describe('ad_preview helpers', () => {
  test('isValidAdId & extractAdId handle query, path, and invalid IDs', () => {
    expect(isValidAdId('abc_123-XYZ')).toBe(true);
    expect(isValidAdId('../secret')).toBe(false);
    expect(isValidAdId('')).toBe(false);

    expect(extractAdId({ query: { id: 'ad123' }, path: '/ad' })).toBe('ad123');
    expect(extractAdId({ query: {}, path: '/ad/ad456' })).toBe('ad456');
    expect(extractAdId({ query: { id: 'ad789' }, path: '/ad/og-image.jpg' })).toBe('ad789');
    expect(extractAdId({ query: { id: 'bad/id' }, path: '/ad' })).toBe(null);
    expect(extractAdId({ query: {}, path: '/ad' })).toBe(null);
  });

  test('isImageProxyRequest detects og_image=1 and /og-image.jpg or /image', () => {
    expect(isImageProxyRequest({ query: { og_image: '1' }, path: '/ad' })).toBe(true);
    expect(isImageProxyRequest({ query: { id: 'ad1' }, path: '/ad/og-image.jpg' })).toBe(true);
    expect(isImageProxyRequest({ query: { id: 'ad1' }, path: '/ad/image/' })).toBe(true);
    expect(isImageProxyRequest({ query: { id: 'ad1' }, path: '/ad' })).toBe(false);
    expect(isImageProxyRequest({ query: {}, path: '/ad/ad1' })).toBe(false);
  });

  test('formatPriceForPreview respects categories and prices', () => {
    expect(formatPriceForPreview({ category: 'Бюро находок', price: 0 })).toBe('Бюро находок');
    expect(formatPriceForPreview({ category: 'Отдам даром', price: 0 })).toBe('Бесплатно');
    expect(formatPriceForPreview({ category: 'Электроника', price: 0 })).toBe('Договорная');
    expect(formatPriceForPreview({ category: 'Электроника', price: 25000 })).toMatch(/25.*000 ₸/);
  });

  test('isJpegBuffer checks JPEG SOI magic bytes', () => {
    expect(isJpegBuffer(Buffer.from([0xFF, 0xD8, 0xFF, 0xE0]))).toBe(true);
    expect(isJpegBuffer(Buffer.from([0x89, 0x50, 0x4E, 0x47]))).toBe(false);
    expect(isJpegBuffer(Buffer.from([0xFF, 0xD8]))).toBe(false);
  });

  test('buildAndroidIntentUrl builds intent URL with Play Store fallback', () => {
    const playUrl = 'https://play.google.com/store/apps/details?id=com.iqmarket.app';
    const intentUrl = buildAndroidIntentUrl('ad_42', playUrl);
    expect(intentUrl).toContain('intent://ad?id=ad_42#Intent;');
    expect(intentUrl).toContain('scheme=iqmarket;');
    expect(intentUrl).toContain('package=com.iqmarket.app;');
    expect(intentUrl).toContain(`S.browser_fallback_url=${encodeURIComponent(playUrl)};end`);
  });

  test('buildAdPreviewHtml generates rich OG tags, safe scripts, and escapes HTML', () => {
    const html = buildAdPreviewHtml({
      adId: 'ad_99',
      data: {
        title: 'Велосипед <script>alert(1)</script>',
        description: 'Почти новый "супер"',
        price: 55000,
        location: 'Шонжы',
        images: ['https://firebasestorage.googleapis.com/v0/b/x/o/photo.jpg'],
        userName: 'Мурат',
      },
    });

    expect(html).toContain('property="og:image" content="https://iq-market-3dc07.web.app/ad/og-image.jpg?id=ad_99"');
    expect(html).toContain('property="og:image:secure_url" content="https://iq-market-3dc07.web.app/ad/og-image.jpg?id=ad_99"');
    expect(html).toContain('property="og:image:type" content="image/jpeg"');
    expect(html).toContain('itemprop="image" content="https://iq-market-3dc07.web.app/ad/og-image.jpg?id=ad_99"');
    expect(html).not.toContain('og:image:width');
    expect(html).not.toContain('og:image:height');
    expect(html).not.toContain('window.location.href');
    expect(html).toContain('intent://ad?id=ad_99#Intent;');
    expect(html).toContain('Чунджа');
    expect(html).not.toContain('<script>alert(1)</script>');
    expect(html).toContain('&lt;script&gt;alert(1)&lt;/script&gt;');
  });

  test('buildAdPreviewHtml falls back to logo.png when ad has no images', () => {
    const html = buildAdPreviewHtml({
      adId: 'ad_no_img',
      data: {
        title: 'Услуги электрика',
        price: 0,
        images: [],
      },
    });

    expect(html).toContain('property="og:image" content="https://iq-market-3dc07.web.app/assets/logo.png"');
    expect(html).toContain('property="og:image:type" content="image/png"');
  });
});
