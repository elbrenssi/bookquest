import 'package:material_ui/material_ui.dart';

import '../models/book.dart';

class BookCover extends StatelessWidget {
  const BookCover(this.book, {super.key, this.width = 48, this.height = 70});
  final Book book;
  final double width, height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      width: width,
      height: height,
      child: book.cover == null
          ? _fallback(context)
          : Image.network(
              book.cover!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(context),
            ),
    ),
  );
  Widget _fallback(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFF7898E6), Color(0xFF3155B6)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: const Icon(Icons.auto_stories_rounded, color: Colors.white),
  );
}

class BookTile extends StatelessWidget {
  const BookTile(
    this.book, {
    super.key,
    this.subtitle,
    this.trailing,
    this.onTap,
  });
  final Book book;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      leading: BookCover(book),
      title: Text(
        book.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        subtitle ?? '${book.author}${book.hasFreeEpub ? ' · Free EPUB' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing:
          trailing ??
          (onTap == null
              ? null
              : Icon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).colorScheme.primary,
                )),
      onTap: onTap,
    ),
  );
}

/// A cover-first card shared by discovery, the library and the home screen.
class BookGridCard extends StatefulWidget {
  const BookGridCard(
    this.book, {
    super.key,
    this.subtitle,
    this.trailing,
    this.onTap,
  });
  final Book book;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  State<BookGridCard> createState() => _BookGridCardState();
}

class _BookGridCardState extends State<BookGridCard> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return AnimatedScale(
      scale: _pressed && !reduceMotion ? .97 : 1,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 140),
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shadowColor: const Color(0x55304489),
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) {
            if (mounted) setState(() => _pressed = value);
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(right: 5, bottom: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x66303E64),
                              offset: Offset(5, 5),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            BookCover(
                              widget.book,
                              width: double.infinity,
                              height: double.infinity,
                            ),
                            Positioned(
                              left: 5,
                              top: 0,
                              bottom: 0,
                              child: Container(
                                width: 2,
                                color: Colors.white.withValues(alpha: .3),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.trailing != null)
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Material(
                            color: theme.colorScheme.surface,
                            shape: const CircleBorder(),
                            child: widget.trailing!,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  widget.book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.subtitle ?? widget.book.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
