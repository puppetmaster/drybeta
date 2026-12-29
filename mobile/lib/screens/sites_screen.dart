import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/screens/site_detail.dart';
import 'package:meteogrimpe_app/widgets/site_card.dart';

class SitesScreen extends StatefulWidget {
  const SitesScreen({required this.controller, super.key});

  final SiteController controller;

  @override
  State<SitesScreen> createState() => _SitesScreenState();
}

class _SitesScreenState extends State<SitesScreen> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;

        return Scaffold(
          appBar: AppBar(title: const Text('Sites BFC')),
          body: controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  itemCount: controller.sites.length,
                  itemBuilder: (context, index) {
                    final site = controller.sites[index];
                    return SiteCard(
                      site: site,
                      isFavorite: controller.isFavorite(site.nom),
                      isLoading: controller.isLoadingSite(site.nom),
                      score: controller.scoreFor(site.nom),
                      weather: controller.weatherFor(site.nom),
                      onFavoriteToggle: () => controller.toggleFavorite(site),
                      onTap: () {
                        final score = controller.scoreFor(site.nom);
                        final weather = controller.weatherFor(site.nom);
                        if (score == null || weather == null) {
                          return;
                        }
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SiteDetailScreen(
                              site: site,
                              score: score,
                              weather: weather,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}
