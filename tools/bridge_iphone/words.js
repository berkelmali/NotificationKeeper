// What the page and its notifications say.
'use strict';
self.WORDS = {
  en: {
    title: 'Device Bridge', intro: 'See the notifications, SMS codes and calls of your Android phone at home here.',
    receiveOnly: 'This phone only receives: Apple lets no app read SMS, calls or the notifications of others. The phone at home has to be an Android with Notification Keeper.',
    privacy: 'Everything is encrypted on the other phone and only opened here. The server sees neither what it says, nor the app, nor what the phones are called.',
    notSetUp: 'This page was put here without a server. Copy config.example.js to config.js and fill it in; supabase/README.md says how.',
    oldBrowser: 'This browser is too old for the bridge. It needs iOS 16.4 or later.',
    install: 'First put it on the Home Screen', installHow: 'Tap Share, then “Add to Home Screen”, and open it from there. Notifications only reach it that way, and a pairing made here would not be known there.',
    name: 'Name of this phone', code: '6-digit code', codeHint: 'On the Android phone, open Settings › Device Bridge and tap “Show a code”.', connect: 'Connect',
    incomplete: 'Enter all 6 digits.', connecting: 'The phones are finding each other…',
    compare: 'Do both screens show this number?', compareWhy: 'If they do, nobody is in between. If not, do not pair: somebody may be reading along.',
    same: 'Yes, the same', different: 'No, different', confirmed: 'Now confirm on the other phone too.', cancel: 'Cancel', again: 'Start again',
    WRONG_CODE: 'That code is wrong or no longer valid.', TOO_MANY: 'Too many tries. Wait ten minutes, then try again.', EXPIRED: 'The time ran out. Start again.',
    ENDED: 'The other phone ended the pairing.', TAMPERED: 'The keys do not match, so nothing was paired. Start again on a network you trust.',
    offline: 'The server cannot be reached. Trying again on its own.', failed: 'Something went wrong. Try again.',
    other: 'The other phone', battery: (n, charging) => `Battery ${n}%${charging ? ', charging' : ''}`, seen: (when) => `Last heard of: ${when}`, silent: 'Silent for over an hour. It may be off or without internet.',
    allow: 'Allow notifications', allowWhy: 'So that a code reaches you while this is closed.', denied: 'Notifications are off. Switch them on in Settings › Notifications › NK Bridge.',
    noPush: 'Notifications are not set up on the server. New things show while this is open.', pushFailed: 'Notifications could not be switched on. Try again later.',
    nothing: 'Nothing has arrived yet.', copy: (code) => `Copy ${code}`, copied: 'Copied', copyFailed: 'Could not be copied', clear: 'Delete everything here', clearSure: 'Delete everything that has arrived on this phone?',
    unpair: 'Unpair', unpairSure: 'Unpair the phones? The keys are deleted here at once. What has already arrived stays.',
    codeIs: (code) => `Code: ${code}`, sms: 'SMS', unknown: 'Unknown number', RINGING: 'Incoming call', MISSED: 'Missed call', ANSWERED: 'Incoming call, answered',
    low: (n) => `Battery ${n}%`, lowBody: 'Once it is empty, nothing more comes from there.', testTitle: 'The bridge works', testBody: (name) => `A test from ${name}. A code would arrive the same way.`, something: 'Something new has arrived', openIt: 'Open to see it.',
  },
  tr: {
    title: 'Cihaz Köprüsü', intro: 'Evdeki Android telefonunun bildirimlerini, SMS kodlarını ve aramalarını burada gör.',
    receiveOnly: 'Bu telefon yalnızca alıcıdır: Apple hiçbir uygulamaya SMS\'leri, aramaları ya da başka uygulamaların bildirimlerini okutmuyor. Evdeki telefon, Notification Keeper kurulu bir Android olmalı.',
    privacy: 'Her şey diğer telefonda şifrelenir ve yalnızca burada açılır. Sunucu ne yazdığını, hangi uygulamadan geldiğini ya da telefonların adını göremez.',
    notSetUp: 'Bu sayfa sunucu bilgisi olmadan konmuş. config.example.js dosyasını config.js adıyla kopyalayıp doldur; nasıl yapılacağı supabase/README.md dosyasında.',
    oldBrowser: 'Bu tarayıcı köprü için çok eski. iOS 16.4 ya da üstü gerekiyor.',
    install: 'Önce Ana Ekrana ekle', installHow: 'Paylaş\'a, sonra “Ana Ekrana Ekle”ye dokun ve oradan aç. Bildirimler yalnızca öyle ulaşır; burada yapılan eşleşme orada bilinmez.',
    name: 'Bu telefonun adı', code: '6 haneli kod', codeHint: 'Android telefonda Ayarlar › Cihaz Köprüsü\'nü aç ve “Kod göster”e dokun.', connect: 'Bağlan',
    incomplete: '6 hanenin hepsini gir.', connecting: 'Telefonlar birbirini buluyor…',
    compare: 'İki ekranda da bu sayı mı yazıyor?', compareWhy: 'Aynıysa arada kimse yok. Farklıysa onaylama: araya giren biri okuyor olabilir.',
    same: 'Evet, aynı', different: 'Hayır, farklı', confirmed: 'Şimdi diğer telefonda da onayla.', cancel: 'İptal', again: 'Baştan başla',
    WRONG_CODE: 'Bu kod yanlış ya da süresi dolmuş.', TOO_MANY: 'Çok fazla deneme oldu. On dakika bekleyip yeniden dene.', EXPIRED: 'Süre doldu. Baştan başla.',
    ENDED: 'Eşleşmeyi diğer telefon bitirdi.', TAMPERED: 'Anahtarlar uyuşmuyor, bu yüzden eşleşme yapılmadı. Güvendiğin bir ağda baştan başla.',
    offline: 'Sunucuya ulaşılamıyor. Kendiliğinden yeniden denenecek.', failed: 'Bir şey ters gitti. Yeniden dene.',
    other: 'Diğer telefon', battery: (n, charging) => `Pil %${n}${charging ? ', şarj oluyor' : ''}`, seen: (when) => `Son haber: ${when}`, silent: 'Bir saatten uzun süredir ses yok. Kapalı ya da internetsiz olabilir.',
    allow: 'Bildirimlere izin ver', allowWhy: 'Burası kapalıyken de kod sana ulaşsın diye.', denied: 'Bildirimler kapalı. Ayarlar › Bildirimler › NK Bridge\'den aç.',
    noPush: 'Sunucuda bildirimler ayarlanmamış. Yeni gelenler burası açıkken görünür.', pushFailed: 'Bildirimler açılamadı. Sonra yeniden dene.',
    nothing: 'Henüz bir şey gelmedi.', copy: (code) => `${code} kodunu kopyala`, copied: 'Kopyalandı', copyFailed: 'Kopyalanamadı', clear: 'Buradakilerin hepsini sil', clearSure: 'Bu telefona gelenlerin hepsi silinsin mi?',
    unpair: 'Eşleşmeyi kaldır', unpairSure: 'Telefonların eşleşmesi kaldırılsın mı? Anahtarlar buradan hemen silinir. Gelmiş olanlar kalır.',
    codeIs: (code) => `Kod: ${code}`, sms: 'SMS', unknown: 'Bilinmeyen numara', RINGING: 'Gelen arama', MISSED: 'Cevapsız arama', ANSWERED: 'Gelen arama, yanıtlandı',
    low: (n) => `Pil %${n}`, lowBody: 'Pili biterse ondan artık hiçbir şey gelmez.', testTitle: 'Köprü çalışıyor', testBody: (name) => `${name} bir deneme gönderdi. Bir kod da böyle gelir.`, something: 'Yeni bir şey geldi', openIt: 'Görmek için aç.',
  },
};
self.LANG = navigator.language.toLowerCase().startsWith('tr') ? 'tr' : 'en';

/** An event as a notification. */
self.noticeOf = (row, device, t = self.WORDS[self.LANG]) => {
  const from = [row.kind === 'sms' ? t.sms : row.label, row.title].filter((part, i, all) => part && all.indexOf(part) === i).join(': ');
  const at = { tag: row.call ? `call ${row.call}` : row.id, timestamp: row.at, data: { id: row.id } };
  switch (row.kind) {
    case 'call': return { ...at, title: t[row.state], body: row.title ?? t.unknown, silent: row.state === 'ANSWERED' };
    case 'battery': return { ...at, title: `${device}: ${t.low(row.percent)}`, body: t.lowBody };
    case 'test': return { ...at, title: t.testTitle, body: t.testBody(device) };
    default: return row.code
      ? { ...at, title: t.codeIs(row.code), body: [from, row.text].filter(Boolean).join('\n') }
      : { ...at, title: from || t.something, body: row.text ?? '' };
  }
};
