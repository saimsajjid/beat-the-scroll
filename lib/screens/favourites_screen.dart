import 'package:flutter/material.dart';
import '../core/bottom_padding.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/study_place.dart';
import '../state/places_controller.dart';
import '../state/progress_controller.dart';
import '../widgets/focus_mascot.dart';
import '../widgets/tactile_box.dart';
import 'nearby_places_screen.dart';
import 'place_details_screen.dart';

class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({
    super.key,
    required this.placesController,
    required this.progressController,
    required this.onExploreNearby,
  });

  final PlacesController placesController;
  final ProgressController progressController;
  final VoidCallback onExploreNearby;

  void _openDetails(BuildContext context, StudyPlace place) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceDetailsScreen(
          place: place,
          placesController: placesController,
          progressController: progressController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: placesController,
      builder: (context, _) {
        final favourites = placesController.favourites;

        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'My Favourites',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${favourites.length} saved ${favourites.length == 1 ? 'place' : 'places'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: favourites.isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        final navClearance =
                            BottomPadding.of(context, minimum: 12, extra: 62);
                        return SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            16,
                            20,
                            navClearance,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight:
                                  (constraints.maxHeight - navClearance - 16)
                                      .clamp(0.0, double.infinity),
                            ),
                            child: Center(
                              child: TactileBox(
                                backgroundColor: Colors.white,
                                radius: 18,
                                shadowOffset: 3,
                                padding:
                                    const EdgeInsets.fromLTRB(22, 26, 22, 22),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 84,
                                          height: 84,
                                          decoration: BoxDecoration(
                                            color: AppColors.orangeSoft,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: AppColors.ink,
                                              width: 1.6,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: const FocusMascot(size: 46),
                                        ),
                                        Positioned(
                                          right: -8,
                                          top: -8,
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: AppColors.blueSoft,
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              border: Border.all(
                                                color: AppColors.ink,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.bookmark_rounded,
                                              size: 16,
                                              color: AppColors.orangeAccent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),
                                    Text(
                                      'No saved spots yet',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Bookmark quiet libraries, study centres, or cafes from Nearby so you can return to them fast.',
                                      textAlign: TextAlign.center,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 18),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        onPressed: () {
                                          AppHaptics.light();
                                          onExploreNearby();
                                        },
                                        icon: const Icon(Icons.place_outlined),
                                        label: const Text('Explore Nearby'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : Scrollbar(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0).copyWith(
                          bottom: BottomPadding.of(
                            context,
                            minimum: 16,
                            extra: 84,
                          ),
                        ),
                        itemCount: favourites.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final place = favourites[index];
                          return StudyPlaceTile(
                            place: place,
                            isFavourite: true,
                            onTap: () => _openDetails(context, place),
                            onToggleFavourite: () async {
                              AppHaptics.light();
                              await placesController.toggleFavourite(place);
                            },
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
