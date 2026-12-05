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
