import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import '../../../shared/index.dart';
import '../../../shared/widgets/layout/courtyard_home_header.dart';
import '../services/explore_audio.dart';
import '../services/explore_store.dart';
import 'explore_navigation.dart';

Future<void> exploreAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) {
      showAppMessage(
        context,
        error is StateError
            ? error.message.toString()
            : 'Could not complete this action. Check your connection or free space and try again.',
      );
    }
  }
}

void openExplore(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class ExplorePage extends StatelessWidget {
  const ExplorePage({
    required this.title,
    required this.child,
    this.actions,
    super.key,
  });
  final String title;
  final Widget child;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = AppMainNavigationRail.usesRail(size);
    final content = SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: child,
        ),
      ),
    );
    return Theme(
      data: Theme.of(context).copyWith(
        chipTheme: ChipTheme.of(context).copyWith(
          selectedColor: AppColors.primary,
          secondarySelectedColor: AppColors.primary,
          checkmarkColor: Colors.white,
          backgroundColor: Colors.white,
          secondaryLabelStyle: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Scaffold(
        extendBody: !wide,
        appBar: AppBar(
          toolbarHeight: BrandedPageTitle.toolbarHeight(context),
          title: BrandedPageTitle(title),
          actions: [
            ...?actions,
            ExploreQuickNavigation(title: title, toolsButton: true),
          ],
        ),
        body: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SafeArea(
                    top: false,
                    right: false,
                    child: ExploreQuickNavigation(title: title, rail: true),
                  ),
                  Expanded(child: content),
                ],
              )
            : Builder(
                builder: (context) => Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom > 0
                        ? 0
                        : (MediaQuery.paddingOf(context).bottom -
                                  (ExploreAudio
                                                  .available
                                                  .value
                                                  ?.mediaItem
                                                  .value ==
                                              null &&
                                          MediaQuery.textScalerOf(
                                                context,
                                              ).scale(1) <=
                                              1.3
                                      ? FloatingNotchedNavigationBar
                                            .raisedAreaHeight
                                      : 0))
                              .clamp(0.0, double.infinity),
                  ),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: content,
                  ),
                ),
              ),
        bottomNavigationBar: wide
            ? const SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [ExplorePlayerBar()],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ExplorePlayerBar(),
                  ExploreQuickNavigation(title: title),
                ],
              ),
      ),
    );
  }
}

class ExploreSyncStatus extends StatelessWidget {
  const ExploreSyncStatus({required this.store, super.key});
  final ExploreStore store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      if (store.conflict != null) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                const Text(
                  'This item also changed on another device. Which version should be kept?',
                ),
                AppButtonGroup(
                  axis: AppButtonGroup.forTextScale(context),
                  children: [
                    TextButton(
                      onPressed: () => exploreAction(
                        context,
                        () => store.resolveConflict(keepLocal: true),
                      ),
                      child: const Text('Keep this device'),
                    ),
                    TextButton(
                      onPressed: () => exploreAction(
                        context,
                        () => store.resolveConflict(keepLocal: false),
                      ),
                      child: const Text('Use cloud version'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }
      if (store.syncError != null) {
        return TextButton.icon(
          onPressed: store.sync,
          icon: const Icon(Icons.cloud_off_outlined),
          label: Text(store.syncError!),
        );
      }
      return const SizedBox.shrink();
    },
  );
}

class ExploreAudioActions extends StatefulWidget {
  const ExploreAudioActions({
    required this.track,
    this.queue,
    this.index = 0,
    this.store,
    this.autoAdvance = true,
    this.label = 'Listen',
    super.key,
  });
  final ExploreTrack track;
  final List<ExploreTrack>? queue;
  final int index;
  final ExploreStore? store;
  final bool autoAdvance;
  final String label;
  @override
  State<ExploreAudioActions> createState() => _AudioActionsState();
}

class _AudioActionsState extends State<ExploreAudioActions> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      FilledButton.tonalIcon(
        onPressed: _busy
            ? null
            : () async {
                setState(() => _busy = true);
                await exploreAction(context, () async {
                  final player = await ExploreAudio.instance();
                  if (!mounted) return;
                  player.onCheckpoint = (track, position) async {
                    await widget.store?.change('reading', 'audio', {
                      'track': track.id,
                      'position': position.inMilliseconds,
                    });
                  };
                  final saved = widget.store?.value('reading', 'audio');
                  await player.open(
                    widget.queue ?? [widget.track],
                    widget.queue == null ? 0 : widget.index,
                    autoAdvance: widget.autoAdvance,
                    position:
                        widget.track.ayahId == null &&
                            saved?['track'] == widget.track.id
                        ? Duration(
                            milliseconds: (saved?['position'] as num? ?? 0)
                                .toInt(),
                          )
                        : Duration.zero,
                  );
                });
                if (mounted) setState(() => _busy = false);
              },
        icon: Icon(_busy ? Icons.hourglass_top : Icons.play_arrow_rounded),
        label: Text(_busy ? 'Opening…' : widget.label),
      ),
      ExploreAudioDownloadButton(track: widget.track),
    ],
  );
}

class ExploreAudioDownloadButton extends StatefulWidget {
  const ExploreAudioDownloadButton({
    required this.track,
    this.tooltip = 'Download audio',
    super.key,
  });
  final ExploreTrack track;
  final String tooltip;
  @override
  State<ExploreAudioDownloadButton> createState() =>
      _AudioDownloadButtonState();
}

class _AudioDownloadButtonState extends State<ExploreAudioDownloadButton> {
  bool _checking = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ExploreDownloads.shared,
    builder: (context, _) {
      final downloads = ExploreDownloads.shared;
      if (downloads.progress.containsKey(widget.track.id)) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 32,
              height: 4,
              child: LinearProgressIndicator(
                value: downloads.progress[widget.track.id],
              ),
            ),
            IconButton(
              tooltip: 'Cancel download',
              onPressed: () => downloads.cancel(widget.track.id),
              icon: const Icon(Icons.close),
            ),
          ],
        );
      }
      if (downloads.files.containsKey(widget.track.id)) {
        return const Tooltip(
          message: 'Available offline',
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              Icons.offline_pin_outlined,
              semanticLabel: 'Available offline',
              color: AppColors.primary,
            ),
          ),
        );
      }
      return IconButton(
        tooltip: _checking ? 'Preparing download' : widget.tooltip,
        onPressed: _checking
            ? null
            : () async {
                setState(() => _checking = true);
                await exploreAction(context, () async {
                  final bytes = await downloads.sizeOf(widget.track);
                  if (!context.mounted) return;
                  final accepted = await confirmAction(
                    context,
                    title: 'Download audio?',
                    message:
                        '${widget.track.title}\n${bytes == null ? "File size is not supplied by the publisher." : "${(bytes / 1048576).toStringAsFixed(1)} MB"}\nAvailable offline after download.',
                    confirm: 'Download',
                  );
                  if (accepted == true) await downloads.download(widget.track);
                });
                if (mounted) setState(() => _checking = false);
              },
        icon: Icon(
          _checking ? Icons.hourglass_top_rounded : Icons.download_outlined,
        ),
      );
    },
  );
}

class ExplorePlayerBar extends StatelessWidget {
  const ExplorePlayerBar({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ExploreAudio?>(
    valueListenable: ExploreAudio.available,
    builder: (context, player, _) => player == null
        ? const SizedBox.shrink()
        : StreamBuilder<MediaItem?>(
            stream: player.mediaItem,
            initialData: player.mediaItem.value,
            builder: (context, item) {
              if (item.data == null) return const SizedBox.shrink();
              return StreamBuilder<PlaybackState>(
                stream: player.playbackState,
                initialData: player.playbackState.value,
                builder: (context, snapshot) {
                  final state = snapshot.data!;
                  final loading = [
                    AudioProcessingState.loading,
                    AudioProcessingState.buffering,
                  ].contains(state.processingState);
                  final title = item.data!.title;
                  final parts = title.split(' · Ayah ');
                  final compact = MediaQuery.sizeOf(context).height < 500;
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                    child: Material(
                      color: AppColors.primaryDark,
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            if (!compact &&
                                MediaQuery.sizeOf(context).width > 350 &&
                                MediaQuery.textScalerOf(context).scale(1) < 1.4)
                              ExcludeSemantics(
                                child: Image.asset(
                                  'assets/explore/explore-quran.png',
                                  width: 48,
                                  height: 48,
                                ),
                              ),
                            Expanded(
                              child: InkWell(
                                onTap: () => _openPlayer(context, player),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: compact ? 0 : 10,
                                  ),
                                  child: compact
                                      ? Tooltip(
                                          message: title,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: 48,
                                            ),
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                loading
                                                    ? 'Loading audio…'
                                                    : title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.bodyMedium(
                                                  context,
                                                ).copyWith(color: Colors.white),
                                              ),
                                            ),
                                          ),
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              parts.first,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.titleMedium(
                                                context,
                                              ).copyWith(color: Colors.white),
                                            ),
                                            Text(
                                              loading
                                                  ? 'Loading audio…'
                                                  : parts.length > 1
                                                  ? 'Ayah ${parts.last} · ${state.playing ? 'Playing' : 'Paused'}'
                                                  : state.playing
                                                  ? 'Now playing'
                                                  : 'Paused',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style:
                                                  AppTextStyles.bodySmall(
                                                    context,
                                                  ).copyWith(
                                                    color: const Color(
                                                      0xFFD2EBE2,
                                                    ),
                                                  ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Audio controls',
                              color: Colors.white,
                              onPressed: () => _openPlayer(context, player),
                              icon: const Icon(Icons.expand_less_rounded),
                            ),
                            IconButton.filled(
                              key: const ValueKey('mini-player-play'),
                              tooltip: state.playing ? 'Pause' : 'Play',
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.secondaryLight,
                                foregroundColor: AppColors.primaryDark,
                              ),
                              onPressed: loading
                                  ? null
                                  : () => exploreAction(
                                      context,
                                      state.playing
                                          ? player.pause
                                          : player.play,
                                    ),
                              icon: loading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.secondaryLight,
                                      ),
                                    )
                                  : Icon(
                                      state.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                            ),
                            IconButton(
                              tooltip: 'Stop audio',
                              color: Colors.white,
                              onPressed: () =>
                                  exploreAction(context, player.stop),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
  );

  Future<void> _openPlayer(BuildContext context, ExploreAudio player) =>
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: AppColors.primaryDark,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : const AnimationStyle(
                duration: Duration(milliseconds: 260),
                reverseDuration: Duration(milliseconds: 200),
              ),
        builder: (_) => _ExploreNowPlaying(player: player),
      );
}

class _ExploreNowPlaying extends StatefulWidget {
  const _ExploreNowPlaying({required this.player});
  final ExploreAudio player;
  @override
  State<_ExploreNowPlaying> createState() => _ExploreNowPlayingState();
}

class _ExploreNowPlayingState extends State<_ExploreNowPlaying> {
  double? _scrub;
  String? _track;
  String _time(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: widget.player.mediaItem,
    initialData: widget.player.mediaItem.value,
    builder: (context, item) {
      if (item.data == null) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Playback stopped',
                  style: TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close player'),
                ),
              ],
            ),
          ),
        );
      }
      if (_track != item.data!.id) {
        _track = item.data!.id;
        _scrub = null;
      }
      return StreamBuilder<PlaybackState>(
        stream: widget.player.playbackState,
        initialData: widget.player.playbackState.value,
        builder: (context, snapshot) {
          final player = widget.player, state = snapshot.data!;
          final duration = item.data!.duration?.inMilliseconds ?? 0;
          final position =
              (_scrub ?? state.updatePosition.inMilliseconds.toDouble())
                  .clamp(0, duration)
                  .toDouble();
          final loading = [
            AudioProcessingState.loading,
            AudioProcessingState.buffering,
          ].contains(state.processingState);
          final index = state.queueIndex ?? 0;
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .88,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Now playing',
                            style: AppTextStyles.titleMedium(
                              context,
                            ).copyWith(color: Colors.white),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close player',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    if (MediaQuery.sizeOf(context).height > 500 &&
                        MediaQuery.textScalerOf(context).scale(1) < 1.5)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Image.asset(
                          'assets/explore/explore-quran.png',
                          height: 170,
                          fit: BoxFit.contain,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      item.data!.title,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineSmall(
                        context,
                      ).copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    if (item.data!.artist?.isNotEmpty == true)
                      Text(
                        item.data!.artist!,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMedium(
                          context,
                        ).copyWith(color: const Color(0xFFD2EBE2)),
                      ),
                    if (loading)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Loading audio…',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    if (player.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          player.error!,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium(
                            context,
                          ).copyWith(color: const Color(0xFFFFE0C0)),
                        ),
                      ),
                    const SizedBox(height: 20),
                    if (duration > 0) ...[
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppColors.secondaryLight,
                          thumbColor: AppColors.secondaryLight,
                          inactiveTrackColor: Colors.white24,
                          overlayColor: AppColors.secondary.withValues(
                            alpha: .15,
                          ),
                        ),
                        child: Slider(
                          value: position,
                          max: duration.toDouble(),
                          semanticFormatterCallback: (v) =>
                              '${_time(v.round())} of ${_time(duration)}',
                          onChanged: loading
                              ? null
                              : (v) => setState(() => _scrub = v),
                          onChangeEnd: (v) async {
                            await exploreAction(
                              context,
                              () => player.seek(
                                Duration(milliseconds: v.round()),
                              ),
                            );
                            if (mounted) setState(() => _scrub = null);
                          },
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _time(position.round()),
                            style: const TextStyle(color: Colors.white70),
                          ),
                          Text(
                            _time(duration),
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 18,
                      runSpacing: 12,
                      children: [
                        IconButton(
                          tooltip: 'Previous recording',
                          color: Colors.white,
                          disabledColor: Colors.white30,
                          iconSize: 34,
                          onPressed: !loading && index > 0
                              ? () => exploreAction(
                                  context,
                                  player.skipToPrevious,
                                )
                              : null,
                          icon: const Icon(Icons.skip_previous_rounded),
                        ),
                        IconButton.filled(
                          key: const ValueKey('full-player-play'),
                          tooltip: state.playing ? 'Pause' : 'Play',
                          iconSize: 40,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.secondaryLight,
                            foregroundColor: AppColors.primaryDark,
                            padding: const EdgeInsets.all(18),
                          ),
                          onPressed: loading
                              ? null
                              : () => exploreAction(
                                  context,
                                  state.playing ? player.pause : player.play,
                                ),
                          icon: loading
                              ? const SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: CircularProgressIndicator(
                                    color: AppColors.primaryDark,
                                    strokeWidth: 3,
                                  ),
                                )
                              : Icon(
                                  state.playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                        ),
                        IconButton(
                          tooltip: 'Next recording',
                          color: Colors.white,
                          disabledColor: Colors.white30,
                          iconSize: 34,
                          onPressed:
                              !loading && index + 1 < player.queue.value.length
                              ? () => exploreAction(context, player.skipToNext)
                              : null,
                          icon: const Icon(Icons.skip_next_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    AppButtonGroup(
                      axis: AppButtonGroup.forTextScale(context),
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor:
                                state.repeatMode == AudioServiceRepeatMode.one
                                ? AppColors.secondaryLight
                                : Colors.white,
                          ),
                          onPressed: () => exploreAction(
                            context,
                            () => player.setRepeatMode(
                              state.repeatMode == AudioServiceRepeatMode.one
                                  ? AudioServiceRepeatMode.none
                                  : AudioServiceRepeatMode.one,
                            ),
                          ),
                          icon: const Icon(Icons.repeat_one_rounded),
                          label: Text(
                            state.repeatMode == AudioServiceRepeatMode.one
                                ? 'Repeat on'
                                : 'Repeat',
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => exploreAction(context, () async {
                            await player.stop();
                            if (context.mounted) Navigator.pop(context);
                          }),
                          icon: const Icon(Icons.stop_rounded),
                          label: const Text('Stop'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
