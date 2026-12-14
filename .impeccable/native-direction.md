# Approved native direction

The user approved all three screen mockups and asked to continue with the same style, using imagegen for needed artwork. Child Learn is the primary composition in the single-comp tool tracker; focused practice and parent Home are separately approved surfaces, not rejected alternatives.

Platform: Flutter Material 3 on Android, adaptive phone/tablet/web layout. Mode: Operate. The approved courtyard illustration, teal-and-ivory palette, Arabic reading panel, learner-specific context, and separate parent/child navigation govern all screens. Native scrolling and large-text accessibility govern responsive height. Use user-pinned bundled Roboto and Noto Naskh Arabic, not browser font matching or CSS scaffolding.

Image-native regions are shipped as five generated imagegen assets: courtyard/book, family welcome, and three transparent Qari portraits. Existing guide IDs are preserved. Exact prompts are in asset-prompts.json and embedded in the PNGs.

Core text and controls are native widgets. Arabic rendering and colour groups come from the unchanged curriculum, not from generated mockup glyphs. Fictional fixture data is confined to tool/courtyard_preview.dart and tests. The normal entrypoint remains lib/main.dart.

Review evidence: Android emulator phone captures of parent Home, child Learn, focused practice, preparation, preview, completion, and stars; widget captures at 320dp and 1000dp with 1x/2x text. No HTML/CSS detector runs because it cannot judge Dart/native widgets. Service and content tests are the behavioural evidence. Parent/child usability with real participants is not yet measured.
