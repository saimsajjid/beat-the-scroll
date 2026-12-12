import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/haversine.dart';
import '../core/theme.dart';
import '../models/place_review.dart';
import '../models/study_place.dart';
import '../services/maps_launcher.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/state_views.dart';
import '../widgets/tactile_box.dart';

class PlaceDetailsScreen extends StatefulWidget {
  const PlaceDetailsScreen({
    super.key,
    required this.place,
    required this.placesController,
    required this.progressController,
  });

  final StudyPlace place;
  final PlacesController placesController;
  final ProgressController progressController;

  @override
  State<PlaceDetailsScreen> createState() => _PlaceDetailsScreenState();
}

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _commentController = TextEditingController();
  int _selectedRating = 0;
  String? _ratingError;
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    if (_selectedRating < 1 || _selectedRating > 5) {
      setState(() => _ratingError = 'Select a rating (1–5 stars).');
      return;
    }
    if (!formValid) return;

    setState(() {
      _ratingError = null;
      _submitting = true;
    });
    AppHaptics.light();

    try {
      final author =
          widget.progressController.profile?.displayName.orPlaceholder('Student') ??
              'Student';
      await widget.placesController.submitReview(
        place: widget.place,
        authorName: author,
        rating: _selectedRating,
        comment: _commentController.text,
      );
      _commentController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review saved.')),
      );
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message.toString())),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save review. Check your connection and retry.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Place Details'),
        actions: [
          ListenableBuilder(
            listenable: widget.placesController,
            builder: (context, _) {
              final isFav = widget.placesController.isFavourite(place.id);
              return IconButton(
                tooltip: isFav ? 'Remove favourite' : 'Save favourite',
                onPressed: () async {
                  AppHaptics.light();
                  try {
                    await widget.placesController.toggleFavourite(place);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isFav
                              ? 'Removed from favourites.'
                              : 'Saved to favourites.',
                        ),
                      ),
                    );
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Could not update favourites right now.'),
                      ),
                    );
                  }
                },
                icon: Icon(
                  isFav
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isFav ? AppColors.orangeAccent : AppColors.ink,
                ),
              );
            },
          ),
        ],
      ),
      body: Scrollbar(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0).copyWith(
            bottom: BottomPadding.of(context, minimum: 24),
          ),
          children: [
            TactileBox(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        place.category == StudyPlaceCategory.library
                            ? Icons.local_library_outlined
                            : place.category == StudyPlaceCategory.cafe
                                ? Icons.local_cafe_outlined
                                : Icons.school_outlined,
                        size: 15,
                        color: place.category == StudyPlaceCategory.library
                            ? AppColors.blueAccent
                            : place.category == StudyPlaceCategory.cafe
                                ? AppColors.orangeAccent
                                : AppColors.greenSafe,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        place.category.label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: place.category == StudyPlaceCategory.library
                                  ? AppColors.blueAccent
                                  : place.category == StudyPlaceCategory.cafe
                                      ? AppColors.orangeAccent
                                      : AppColors.greenSafe,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '•',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      Text(
                        '${formatDistanceKm(place.distanceKm)} away',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    place.name.orPlaceholder('Study Spot'),
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    text: place.address.orPlaceholder('Address unavailable'),
                  ),
                  if (place.openingHours.isUsable) ...[
                    const SizedBox(height: 6),
                    _InfoRow(
                      icon: Icons.schedule_rounded,
                      text: place.openingHours!,
                    ),
                  ],
                  if (place.phone.isUsable) ...[
                    const SizedBox(height: 6),
                    _InfoRow(
                      icon: Icons.phone_outlined,
                      text: place.phone!,
                    ),
                  ],
                  if (place.hasWifi) ...[
                    const SizedBox(height: 6),
                    const _InfoRow(
                      icon: Icons.wifi_rounded,
                      text: 'Wi-Fi available',
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        AppHaptics.light();
                        final opened = await MapsLauncher.openDirections(
                          lat: place.lat,
                          lon: place.lon,
                          label: place.name.orPlaceholder('Study Spot'),
                        );
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No maps app found to open directions.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.directions_rounded, size: 19),
                      label: const Text('Get Directions'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Review Form
            Text(
              'Rate & Review',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            TactileBox(
              backgroundColor: AppColors.surfaceGrey,
              shadowOffset: 0,
              borderWidth: 1.5,
              borderColor: AppColors.lineGrey,
              padding: const EdgeInsets.all(14),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Your rating:',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var star = 1; star <= 5; star++)
                                  IconButton(
                                    onPressed: _submitting
                                        ? null
                                        : () {
                                            AppHaptics.selection();
                                            setState(() {
                                              _selectedRating = star;
                                              _ratingError = null;
                                            });
                                          },
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 38,
                                      minHeight: 38,
                                    ),
                                    icon: Icon(
                                      star <= _selectedRating
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      color: AppColors.orangeAccent,
                                      size: 28,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_ratingError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _ratingError!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _commentController,
                      enabled: !_submitting,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        fillColor: Colors.white,
                        labelText: 'How is the noise level, seating, or Wi-Fi?',
                        counterText: '',
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.length < 3) {
                          return 'Write at least 3 characters about this spot.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _submitting ? null : _submitReview,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Post Review'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Reviews List
            StreamBuilder<List<PlaceReview>>(
              stream: widget.placesController.watchPlaceReviews(place.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return const StateFeedbackCard(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load reviews',
                    message: 'Reviews will load once your connection is back.',
                    isError: true,
                  );
                }

                final reviews = snapshot.data ?? const [];
                final avg = reviews.isEmpty
                    ? null
                    : reviews.fold<int>(0, (s, r) => s + r.rating) /
                        reviews.length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Student Reviews (${reviews.length})',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (avg != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.orangeSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.ink),
                            ),
                            child: Text(
                              '${avg.toStringAsFixed(1)} ★',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (reviews.isEmpty)
                      const StateFeedbackCard(
                        icon: Icons.rate_review_outlined,
                        title: 'No reviews yet',
                        message:
                            'Be the first student to share how good this place is for studying.',
                      )
                    else
                      ...reviews.map(
                        (review) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.lineGrey),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        review.authorName
                                            .orPlaceholder('Student'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    Text(
                                      '${'★' * review.rating}${'☆' * (5 - review.rating)}',
                                      style: const TextStyle(
                                        color: AppColors.orangeAccent,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  review.comment,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  review.createdAt.formattedDayOrDate(),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
