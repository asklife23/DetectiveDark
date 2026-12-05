# Aşama 5 — Bulmacalar ve vaka akışı (devlog)

### Adım 5.1 — Bulmaca altyapısı (2026-12-05)
- **Ne yaptık:** Bütün bulmacaların ortak iskeletini kurduk; henüz gerçek bir bulmaca türü yok (ilki 5.2'deki tuş
  takımı). Yeni feature `features/puzzles/`: `PuzzleDefinition` (soyut taban: `id`, `visual`, `onSolved`, `wrongSay`;
  her tür bir alt sınıf ve kendi dokunma bölgelerini `tapAreas` ile söyler), `PuzzleCatalogRepository`, üç use case
  (`SolvePuzzle`, `SavePuzzleState`, `ReportWrongAttempt`), `PuzzleCubit` ve çizim katmanları. Kural diline yeni
  etki `{"openPuzzle": id}` ve yeni koşul `{"puzzleSolved": id}` (sınıf adı `HasSolved`) eklendi. Kayıt v1 → v2:
  `solvedPuzzles` ve `puzzleStates`. `SceneBloc` açık bulmacayı (`activePuzzleId`) bilir; o sırada sahne dokunuşları,
  inceleme, konuşma ve eşya paneli etkisizdir, Geri önce bulmacayı kapatır. Bulmaca, sahne alanını kaplayan bir
  katmandır ve sahneyle aynı hattan çizilir: `SceneVisualView`'a filtrenin **altında** çizilecek içerik için bir yuva
  (`underFilter`) açıldı. Doğrulayıcı (`PuzzleValidator`) ve geliştirici menüsündeki "bulmacayı çöz" de hazır.
- **Neden:** 5.2 (tuş takımı) ve 5.8 (yön bulmacası) aynı şeyleri paylaşıyor: bir yakın plan görseli, dokunma
  bölgeleri, "çözüldü" bilgisi ve çözülünce olanlar. Bunları bir kez, sahte bir türle test ederek kurmak her yeni türü
  küçük bir alt sınıfa indiriyor. Çözümün etki hattından geçmesi (ADR 0014) "çözüldü" işaretinin, `onSolved`'un ve
  tetikleyicilerin **tek kayıtta** yazılmasını garanti ediyor: yarım kalmış bir çözüm olamaz.
- **Önemli dosyalar:** `lib/features/puzzles/` (domain, data, presentation), `lib/app/game/scene_puzzle_area.dart`,
  `lib/core/di/register_puzzles.dart`, `lib/features/scene_engine/domain/entities/effect.dart` ve `condition.dart`,
  `lib/features/progress/data/migrations/save_migrations.dart`, `test/fixtures/saves/save_v2.json`,
  `test/features/puzzles/`, `test/features/scene_engine/puzzle_rules_test.dart`, `docs/adr/0020-...`.
- **Telefonda nasıl test edilir:** Bu adımda oyunda bulmaca içeriği yok; görünür bir değişiklik beklenmez.
  `flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json` → dikey dilim eskisi gibi
  oynanıyor mu, bir şey bozulmadı mı, ona bak. Eski kayıt (v1) uygulamayı güncelleyince kaybolmamalı: önce eski
  sürümde biraz oyna, sonra bu sürümü kur, aynı yerden devam etmelisin.
- **Öğrenme notu:** **Soyut sınıf + alt sınıf** bir "sözleşme"dir: `PuzzleDefinition` her bulmacanın ne taşıyacağını
  söyler, nasıl çizileceğini ve nereye dokunulacağını alt sınıf doldurur. Böylece cubit, doğrulayıcı ve kayıt kodu
  türden habersiz çalışır; yeni tür eklemek onları değiştirmez (açık/kapalı ilkesi). Testte gerçek tür yokken
  `SwitchPuzzle` adında **sahte bir alt sınıf** kullandık: iskeleti, üstüne ilk gerçek tür gelmeden doğrulamanın yolu
  budur. Bir de kayıt dersi: `watch()` akışına abone olunca mevcut değer hemen bir kez gelir; "kaç kez kaydedildi"
  sayarken önce o ilk değeri boşaltmak gerekir (son kırık test buydu).

### Adım 5.2 — Rakamlı tuş takımı (2026-12-05)
- **Ne yaptık:** İlk gerçek bulmaca türü: şifreli kilit. `KeypadPuzzle` tuşları (ızgara veya tek tek), göstergeyi ve
  çözümü taşır; "bu tuşa basınca ne olur" kuralı (`press`) saf bir metottur: hane ekler, `clear` siler, `enter` dener;
  `enter` tuşu yoksa hane sayısı çözüme ulaşınca kendiliğinden dener. Girilen haneler `PuzzleCubit`'in geçici
  durumudur, kaydedilmez. Göstergedeki ve tuşlardaki rakamları oyun çizer (filtrenin altında, overlay stiliyle);
  tuşlara dokununca kısa bir parlama olur, yanlış kod bir an yanıp söner. Demo: holde bir kasa; şifre `1742` = villa
  kapı numarası (17) + çarşıdaki kafe kapısının numarası (42); sırayı kasadaki "HOME · CAFÉ" plakası söyler. Kasa
  açılınca yarım fotoğraf panele, defter (ledger) not defterine gelir; tekrar dokununca yalnızca "boş" repliği.
- **Neden:** Kilit, bir dedektif oyununun en tanıdık bulmacasıdır ve oyuncudan iki ayrı yerde gördüğü bilgiyi
  birleştirmesini ister. Rakamları oyunun çizmesi (ADR 0011) cevabın her zaman okunur olmasını garanti eder ve yapay
  zekâyla üretilecek görsellerde bozuk rakam riskini ortadan kaldırır. Kuralın saf olması (girdi → çıktı, yan etkisiz)
  onu arayüz olmadan, milisaniyede test etmemizi sağlıyor.
- **Önemli dosyalar:** `lib/features/puzzles/domain/entities/keypad_puzzle.dart`,
  `lib/features/puzzles/data/models/keypad_parsing.dart`, `lib/features/puzzles/presentation/widgets/keypad_layers.dart`,
  `lib/features/puzzles/presentation/cubit/puzzle_cubit.dart` (`pressKey`), `lib/core/widgets/overlay_text.dart`,
  `lib/core/placeholders/strongbox_painters.dart`, `assets/content/cases/case01/chapters/ch01/puzzles.json`,
  `test/features/puzzles/keypad_*_test.dart`, `test/helpers/acceptance_scenario_puzzles.dart`.
- **Telefonda nasıl test edilir:**
  `flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json` → villaya gir, holde sağdaki
  kasaya dokun → kasanın yakın planı açılır, sol üstte Geri görünür. `1234` + yeşil tuş → göstergede kod yanıp söner,
  dedektif yorum yapar. Geri → hol. Kasayı tekrar aç, `1742` + yeşil tuş → kasa açılır, yarım fotoğraf panele uçar.
  Kasaya bir daha dokun → yalnızca "Empty now". Aynısını Windows'ta fareyle dene
  (`flutter run -d windows -t lib/main_dev.dart --dart-define-from-file=env/dev.json`). Geliştirici menüsündeki
  "strongbox_solved" preset'i doğrudan kasası açılmış holü yükler.
- **Öğrenme notu:** **Geçici durum ile kalıcı durumu ayırmak:** "kasa açıldı" kalıcıdır (kayıtta, etki hattından
  geçer); "göstergede 17 yazıyor" geçicidir (yalnızca cubit'in belleğinde, bulmaca kapanınca silinir). Her şeyi kayda
  yazmak hem gereksiz disk yazımı hem de "yarım yazılmış şifreyle uygulama kapandı" gibi tuhaf durumlar doğururdu.
  Bir de **sealed sınıf** dersi: `press` metodu `KeypadTyped` / `KeypadAttempt` / `KeypadUnchanged` döndürür; Dart
  `switch` bunların hepsini ele almamızı derleme anında zorunlu kılar, böylece "deneme"yi unutmak mümkün olmaz.

### Adım 5.7 — Eşya birleştirme ve eşyanın içini açma (2026-12-05)
- **Ne yaptık:** Eşyalar artık birbirleriyle ve kendi başlarına da kullanılabiliyor. `items.json`'da bir eşyaya
  sahnedeki hotspot'larla aynı dilde `interactions` yazılıyor. Panelde A seçiliyken B'ye dokununca iki yön denenir
  (B'nin "A ile" kuralı, yoksa A'nın "B ile" kuralı), hiçbiri yoksa dedektif genel tepkiyi verir. Eşyanın inceleme
  kartında, eşyasız bir kuralı varsa "Open" düğmesi çıkar (zarfın içinden mektup çıkması gibi). Demo: çarşıdaki
  kafe masasında fotoğrafın sağ yarısı; iki yarım birleşince bantlanmış fotoğraf gelir. ADR 0024 yazıldı.
- **Neden:** "İki şeyi birleştirmek" macera oyunlarının temel bulmacalarındandır ve yeni bir arayüz öğretmez (aynı
  panel, aynı seçim). Kuralı eşyanın içine yazmak içerik yazarı için doğal; ama kodda o kuralları `inventory` değil
  `scene_engine` okur, çünkü `inventory` kural sınıflarını import etseydi iki feature birbirini import ederdi
  (döngü). Çözümleyiciyi "hotspot" yerine "kural listesi" alacak şekilde genelleştirdik; hotspot'lar ve eşyalar aynı
  kodu kullanıyor.
- **Önemli dosyalar:** `lib/features/scene_engine/domain/usecases/combine_items.dart` ve `open_item.dart`,
  `lib/features/scene_engine/data/models/item_rules_parsing.dart`, `interaction_resolver.dart`, `scene_bloc.dart`
  (`ItemsCombined`, `ItemOpened`), `lib/app/game/hud_side_panel.dart`, `lib/core/widgets/fly_anchors.dart`,
  `lib/core/placeholders/photo_painters.dart`, `docs/adr/0024-item-interactions.md`,
  `test/features/scene_engine/item_rules_test.dart`.
- **Telefonda nasıl test edilir:** dev ile çalıştır → kasayı aç (`1742`) → çarşıya git, kafe masasındaki kağıda
  dokun (sağ yarım panele gelir) → paneldeki sol yarıma dokun (seçilir) → sağ yarıma dokun → ikisi düşer, bantlanmış
  fotoğraf gelir. Ters sırayla da dene (önce sağ, sonra sol). Seçiliyken aynı eşyaya tekrar dokunmak seçimi bırakır.
  İlgisiz iki eşya: yalnızca "That won't do anything here".
- **Öğrenme notu:** **Bağımlılık yönü bir tasarım kısıtıdır, engel değil.** Kuralın "doğal yeri" eşya olsa da onu
  okuyan kodu, kuralların dilini zaten bilen feature'a (`scene_engine`) koyduk; veri aynı dosyada durur, iki feature
  aynı dosyanın farklı kısımlarını okur. Bir de **GlobalKey** dersi: bir `GlobalKey` ağaçta aynı anda yalnızca bir
  yerde olabilir. Geçiş animasyonu (`AnimatedSwitcher`) eski ve yeni listeyi bir an birlikte çizdiğinde aynı anahtar
  iki yerde oluyordu; çözüm anahtarı "isme" değil "örneğe" bağlamak oldu.

### Adım 5.9 — Sayfalı not (2026-12-05)
- **Ne yaptık:** Çok sayfalı belgeler (günlük, defter) not defterinde sayfa sayfa okunuyor. `notes.json`'da bir not
  ya tek `bodyKey` ya da `pages` (metin anahtarı listesi) taşır; ikisi birden veya hiçbiri yükleme hatasıdır. Domain'de
  not her zaman bir sayfa listesidir (tek gövde = tek sayfa), böylece arayüz iki ayrı durumu bilmek zorunda kalmaz.
  Defterde ileri / geri düğmeleri ve "2 / 5" göstergesi var; hangi sayfada olunduğu arayüz durumudur (kaydedilmez,
  başka not açılınca ilk sayfaya döner). Kişi dosyalarındaki satırlar her sayfanın altında görünür. Demo: kasadan
  çıkan defter iki sayfa.
- **Neden:** Uzun bir belgeyi tek kaydırmalı metinde okumak hem yorucu hem de "sayfa çevirme" hissini kaybettirir;
  hikaye ilerideki bölümlerde günlük gibi belgeler kullanacak. Not bir bütün olarak kanıttır: suçlamada sayfa değil
  not seçilir, bu yüzden kayıt şekli hiç değişmedi.
- **Önemli dosyalar:** `lib/features/notebook/domain/entities/note_definition.dart` (`pages`),
  `lib/features/notebook/data/models/note_dto.dart`, `lib/features/notebook/presentation/cubit/notebook_cubit.dart`
  (`nextPage`, `previousPage`), `lib/features/notebook/presentation/widgets/note_page.dart`,
  `test/features/notebook/paged_notes_test.dart`.
- **Telefonda nasıl test edilir:** dev ile çalıştır → kasayı aç (`1742`) → not defterini aç → "Documents" →
  "Ledger from the strongbox" → altta "1 / 2" ve oklar; sağ ok → ikinci sayfa, sol ok → birinci. Mektup gibi tek
  sayfalı notlarda ok görünmemeli.
- **Öğrenme notu:** **Veriyi tek biçime normalleştirmek:** JSON iki biçim kabul ediyor (yazar için rahat), ama veri
  katmanı onu domain'e tek biçimde (her zaman liste) veriyor. Böylece "tek gövde mi, sayfalı mı?" sorusu yalnızca bir
  yerde (DTO'da) sorulur; arayüz ve doğrulayıcı her notu aynı şekilde işler. Dart 3'ün **kayıt (record) desen
  eşleştirmesi** (`switch ((bodyKey, pages))`) "tam olarak biri" kuralını dört durumu tek tek yazarak okunur kıldı.
