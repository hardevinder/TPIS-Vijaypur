import 'package:flutter/material.dart';

import 'offline_cache.dart';

/// Reads that failed on the page now open. Many older pages show zeros or
/// "nothing found" when the server fails; [LoadFailureBanner] says so for all
/// of them. A later success for the same address, or leaving the page, clears
/// it. Refusals (4xx) are not counted: optional sources are often not
/// permitted for a role.
class LoadFailures {
  LoadFailures._();
  static final _paths = <String>{};
  static final any = ValueNotifier<bool>(false);

  static void note(String method, Uri url, {required bool failed}) {
    if (method != 'GET') return;
    failed ? _paths.add(url.path) : _paths.remove(url.path);
    any.value = _paths.isNotEmpty;
  }

  static void clear() {
    _paths.clear();
    any.value = false;
  }
}

/// A one-line notice under the page.
class NoticeBar extends StatelessWidget {
  final String text;
  final VoidCallback? onClose;
  const NoticeBar(this.text, {super.key, this.onClose});

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF7A4B00),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Semantics(
                      liveRegion: true,
                      child: Text(text,
                          style: const TextStyle(color: Colors.white))),
                ),
              ),
              // No tooltip: this sits above the Navigator, without an Overlay.
              if (onClose != null)
                IconButton(
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.white, semanticLabel: 'Close notice')),
            ]),
          ),
        ),
      );
}

class LoadFailureBanner extends StatelessWidget {
  const LoadFailureBanner({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: LoadFailures.any,
        builder: (context, any, _) =>
            any && OfflineCache.showingSaved.value == null
                ? const NoticeBar(
                    'Some information could not be loaded, so this page may be '
                    'incomplete. Refresh to try again.',
                    onClose: LoadFailures.clear)
                : const SizedBox.shrink(),
      );
}
