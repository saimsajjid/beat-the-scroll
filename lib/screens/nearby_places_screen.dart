import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../core/haversine.dart';
import '../core/theme.dart';
import '../models/study_place.dart';
import '../services/location_service.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/state_views.dart';
import '../widgets/tactile_box.dart';
import 'place_details_screen.dart';

class NearbyPlacesScreen extends StatefulWidget {
  const NearbyPlacesScreen({
    super.key,
    required this.placesController,
    required this.progressController,
  });

  final PlacesController placesController;
  final ProgressController progressController;

  @override
  State<NearbyPlacesScreen> createState() => _NearbyPlacesScreenState();
}

class _NearbyPlacesScreenState extends State<NearbyPlacesScreen>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.placesController.loadNearbyPlaces();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !widget.placesController.hasLoadedOnce &&
        !widget.placesController.isLoading &&
        widget.placesController.errorMessage != null) {
      widget.placesController.loadNearbyPlaces(forceRefresh: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  void _openDetails(StudyPlace place) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceDetailsScreen(
          place: place,
          placesController: widget.placesController,
          progressController: widget.progressController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.placesController,
      builder: (context, _) {
        final controller = widget.placesController;
        final places = controller.filteredPlaces;

        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nearby Study Places',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          controller.userLat != null
                              ? 'Sorted nearest first'
                              : 'Libraries, study centres, and cafes',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) {
                        setState(() {});
                        controller.updateSearchQuery(v);
                      },
                      decoration: InputDecoration(
                        hintText: 'Search by name or street...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                  controller.clearSearchQuery();
                                },
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: StudyPlaceCategory.values.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, index) {
                          final cat = StudyPlaceCategory.values[index];
                          final selected = controller.selectedCategory == cat;
                          return ChoiceChip(
                            label: Text(cat.label),
                            selected: selected,
                            onSelected: (_) {
                              AppHaptics.selection();
                              controller.selectCategory(cat);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: _buildBody(controller, places),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(PlacesController controller, List<StudyPlace> places) {
    final navClearance = BottomPadding.of(context, minimum: 12, extra: 62);

    if (controller.isLoading && places.isEmpty) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, navClearance),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Finding nearby study places...'),
            ],
          ),
        ),
      );
    }

    if (controller.errorMessage != null && places.isEmpty) {
      final kind = controller.locationFailureKind;
      String actionLabel = 'Try Again';
      VoidCallback onAction = () => controller.loadNearbyPlaces(forceRefresh: true);
      String? secondaryLabel;
      VoidCallback? onSecondary;

      if (kind == LocationFailureKind.serviceDisabled) {
        actionLabel = 'Open GPS Settings';
        onAction = () => controller.openLocationSettings();
        secondaryLabel = 'Retry';
        onSecondary = () => controller.loadNearbyPlaces(forceRefresh: true);
      } else if (kind == LocationFailureKind.permissionDeniedForever) {
        actionLabel = 'Open App Settings';
        onAction = () => controller.openAppSettings();
        secondaryLabel = 'Retry';
        onSecondary = () => controller.loadNearbyPlaces(forceRefresh: true);
      }

      return LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, navClearance),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - navClearance - 16)
                    .clamp(0.0, double.infinity),
              ),
              child: Center(
                child: StateFeedbackCard(
                  icon: kind != null
                      ? Icons.location_off_outlined
                      : Icons.wifi_off_rounded,
                  title: kind != null ? 'Location needed' : 'Could not load places',
                  message: controller.errorMessage!,
                  actionLabel: actionLabel,
                  onAction: onAction,
                  secondaryLabel: secondaryLabel,
                  onSecondary: onSecondary,
                  isError: true,
                ),
              ),
            ),
          );
        },
      );
    }

    if (places.isEmpty) {
      return LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, navClearance),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - navClearance - 16)
                    .clamp(0.0, double.infinity),
              ),
              child: Center(
                child: StateFeedbackCard(
                  icon: Icons.search_off_rounded,
                  title: 'No matching study spots',
                  message: _searchController.text.isNotEmpty
                      ? 'Try clearing your search or switching category filters.'
                      : 'No libraries, study centres, or cafes found nearby.',
                  actionLabel: _searchController.text.isNotEmpty
                      ? 'Clear Search'
                      : 'Refresh Area',
                  onAction: () {
                    if (_searchController.text.isNotEmpty) {
                      _searchController.clear();
                      setState(() {});
                      controller.clearSearchQuery();
                    } else {
                      controller.loadNearbyPlaces(forceRefresh: true);
                    }
                  },
                ),
              ),
            ),
          );
        },
      );
    }

    return Scrollbar(
      child: RefreshIndicator(
        onRefresh: () => controller.loadNearbyPlaces(forceRefresh: true),
        child: ListView.separated(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0).copyWith(
            bottom: BottomPadding.of(context, minimum: 16, extra: 84),
          ),
          itemCount: places.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            final place = places[index];
            final isFav = controller.isFavourite(place.id);
            return StudyPlaceTile(
              place: place,
              isFavourite: isFav,
              onTap: () => _openDetails(place),
              onToggleFavourite: () async {
                AppHaptics.light();
                try {
                  await controller.toggleFavourite(place);
                } catch (_) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not update favourite. Check internet.'),
                    ),
                  );
                }
              },
            );
          },
        ),
      ),
    );
  }
}

class StudyPlaceTile extends StatelessWidget {
  const StudyPlaceTile({
    super.key,
    required this.place,
    required this.isFavourite,
    required this.onTap,
    required this.onToggleFavourite,
  });

  final StudyPlace place;
  final bool isFavourite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavourite;

  IconData _categoryIcon(StudyPlaceCategory cat) {
    switch (cat) {
      case StudyPlaceCategory.library:
        return Icons.local_library_outlined;
      case StudyPlaceCategory.studyCentre:
        return Icons.school_outlined;
      case StudyPlaceCategory.cafe:
        return Icons.local_cafe_outlined;
      case StudyPlaceCategory.all:
        return Icons.place_outlined;
    }
  }

  Color _categoryAccent(StudyPlaceCategory cat) {
    switch (cat) {
      case StudyPlaceCategory.library:
        return AppColors.blueAccent;
      case StudyPlaceCategory.studyCentre:
        return AppColors.greenSafe;
      case StudyPlaceCategory.cafe:
        return AppColors.orangeAccent;
      case StudyPlaceCategory.all:
        return AppColors.ink;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _categoryAccent(place.category);
    return TactileBox(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_categoryIcon(place.category), size: 15, color: accent),
                    const SizedBox(width: 5),
                    Text(
                      place.category.label,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: accent,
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
                      formatDistanceKm(place.distanceKm),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (place.hasWifi) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.wifi_rounded,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  place.name.orPlaceholder('Study Spot'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  place.address.orPlaceholder('Address unavailable'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: isFavourite ? 'Remove from favourites' : 'Save favourite',
            onPressed: onToggleFavourite,
            icon: Icon(
              isFavourite
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: isFavourite ? AppColors.orangeAccent : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
