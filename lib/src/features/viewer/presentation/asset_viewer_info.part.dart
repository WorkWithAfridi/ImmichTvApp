part of 'asset_viewer_screen.dart';

class _AssetInfoPanel extends StatelessWidget {
  const _AssetInfoPanel({
    required this.detail,
    required this.isLoading,
    required this.closeFocusNode,
    required this.onClose,
  });

  final AssetDetail? detail;
  final bool isLoading;
  final FocusNode closeFocusNode;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Positioned(
      top: 72,
      bottom: 128,
      right: Space.s32,
      child: FocusTraversalGroup(
        child: Container(
          width: 360,
          decoration: BoxDecoration(
            color: const Color(0xE6111820),
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: ZoraColors.borderStrong),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(Space.s24),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: ZoraColors.focus,
                      size: 20,
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Text(
                        'Asset info',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: ZoraColors.text,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TvFocusable(
                      focusNode: closeFocusNode,
                      onPressed: onClose,
                      builder: (context, focusState) {
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            color: focusState.isFocused
                                ? ZoraColors.focus.withValues(alpha: 0.24)
                                : ZoraColors.transparent,
                            borderRadius: BorderRadius.circular(Radii.control),
                            border: Border.all(
                              color: focusState.isFocused
                                  ? ZoraColors.focus
                                  : ZoraColors.borderStrong,
                            ),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(Space.s8),
                            child: Icon(Icons.close_rounded, size: 18),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : detail == null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(Space.s24),
                              child: Text(
                                'Details are not available for this photo.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: ZoraColors.textMuted,
                                ),
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(Space.s24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (detail!.description.isNotEmpty)
                                  _InfoRow(
                                    label: 'Description',
                                    value: detail!.description,
                                  ),
                                if (detail!.camera.isNotEmpty)
                                  _InfoRow(
                                    label: 'Camera',
                                    value: detail!.camera,
                                  ),
                                if (detail!.takenAt != null)
                                  _InfoRow(
                                    label: 'Taken',
                                    value: detail!.takenAt!.toLocal().toString(),
                                  ),
                                if (detail!.location.isNotEmpty)
                                  _InfoRow(
                                    label: 'Location',
                                    value: detail!.location,
                                  ),
                                if (detail!.originalFileName.isNotEmpty)
                                  _InfoRow(
                                    label: 'File',
                                    value: detail!.originalFileName,
                                  ),
                                for (final entry in detail!.metadata.entries)
                                  _InfoRow(
                                    label: entry.key,
                                    value: entry.value,
                                  ),
                                if (detail!.ocrTexts.isNotEmpty) ...[
                                  const SizedBox(height: Space.s16),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.text_fields_rounded,
                                        size: 16,
                                        color: ZoraColors.warningText,
                                      ),
                                      const SizedBox(width: Space.s8),
                                      Text(
                                        'Detected text',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(color: ZoraColors.text),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.s12),
                                  ...detail!.ocrTexts.map(
                                    (text) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: Space.s12,
                                      ),
                                      child: Text(
                                        text,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(color: ZoraColors.text),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: ZoraColors.textMuted,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(color: ZoraColors.text),
          ),
        ],
      ),
    );
  }
}

class _ToggleInfoIntent extends Intent {
  const _ToggleInfoIntent();
}
