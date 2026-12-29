import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';
import 'package:meteogrimpe_app/widgets/site_detail/conditions_summary.dart';
import 'package:meteogrimpe_app/widgets/site_detail/score_wheel.dart';

class SiteDetailScreen extends StatelessWidget {
  const SiteDetailScreen({
    required this.site,
    required this.score,
    required this.weather,
    super.key,
  });

  final Site site;
  final CCSResult score;
  final WeatherData weather;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SiteDetailBody(
          site: site,
          score: score,
          weather: weather,
          title: site.nom,
          subtitle: site.town,
          showTitle: true,
          showBackButton: true,
        ),
      ),
    );
  }
}

class SiteDetailBody extends StatelessWidget {
  const SiteDetailBody({
    required this.site,
    required this.score,
    required this.weather,
    required this.title,
    this.subtitle,
    this.scoreContext,
    this.showTitle = false,
    this.showBackButton = false,
    this.scrollable = true,
    super.key,
  });

  final Site site;
  final CCSResult score;
  final WeatherData weather;
  final String title;
  final String? subtitle;
  final String? scoreContext;
  final bool showTitle;
  final bool showBackButton;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scoreColor = getRatingColor(score.rating);
    final children = <Widget>[
      if (showTitle) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showBackButton) ...[
              InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: theme.textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ] else if (subtitle != null && subtitle!.isNotEmpty) ...[
        Text(
          subtitle!,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: theme.textTheme.bodySmall?.color),
        ),
        const SizedBox(height: 16),
      ],
      if (weather.currentPrecipitation > 0.1) ...[
        _AlertBanner(
          color: const Color(0xFF2468B0),
          icon: Icons.water_drop,
          text:
              'Pluie en cours: ${weather.currentPrecipitation.toStringAsFixed(1)} mm',
        ),
        const SizedBox(height: 12),
      ],
      if (score.thunderstormAlert || weather.thunderstormProbability > 30) ...[
        _AlertBanner(
          color: const Color(0xFFA01414),
          icon: Icons.thunderstorm,
          text: 'Risque orageux: ${weather.thunderstormProbability.round()}%',
        ),
        const SizedBox(height: 12),
      ],
      ConditionsSummary(weather: weather),
      const SizedBox(height: 12),
      ScoreWheel(score: score),
      const SizedBox(height: 12),
      _ForecastCard(
        site: site,
        weather: weather,
        evaluationTime: score.evaluatedAt,
      ),
      const SizedBox(height: 12),
      _ScoreBreakdownCard(site: site, weather: weather, score: score),
      const SizedBox(height: 12),
      _InfoCard(site: site, score: score, scoreContext: scoreContext),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              scoreColor.withValues(alpha: 0.12),
              theme.scaffoldBackgroundColor,
            ),
            theme.scaffoldBackgroundColor,
          ],
        ),
      ),
      child: scrollable
          ? ListView(padding: const EdgeInsets.all(16), children: children)
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: children),
            ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({
    required this.color,
    required this.icon,
    required this.text,
  });

  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.site, required this.score, this.scoreContext});

  final Site site;
  final CCSResult score;
  final String? scoreContext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = theme.colorScheme.outline;
    final surfaceColor = theme.colorScheme.surface;
    final labelColor = theme.textTheme.bodySmall?.color;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Site et lecture du score',
            style: TextStyle(
              color: labelColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),
          if (scoreContext != null && scoreContext!.isNotEmpty) ...[
            Text(
              scoreContext!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _MetaPill(label: 'Roche', value: rockTypeLabel(site.rockType)),
              _MetaPill(
                label: 'Orient.',
                value: site.wallOrientations.join(' · '),
              ),
              _MetaPill(
                label: 'Vent',
                value: windExposureLabel(site.windExposure),
              ),
              _MetaPill(label: 'Voies', value: '${site.numberOfRoutes ?? '-'}'),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            score.summaryMessage,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color,
              height: 1.45,
            ),
          ),
          if (score.limitingFactor.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Facteur limitant: ${score.limitingFactor}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ForecastCard extends StatefulWidget {
  const _ForecastCard({
    required this.site,
    required this.weather,
    required this.evaluationTime,
  });

  final Site site;
  final WeatherData weather;
  final DateTime evaluationTime;

  @override
  State<_ForecastCard> createState() => _ForecastCardState();
}

class _ForecastCardState extends State<_ForecastCard> {
  int _selectedDays = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prévisions',
            style: TextStyle(
              color: theme.textTheme.bodySmall?.color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('24 h')),
              ButtonSegment(value: 3, label: Text('3 j')),
              ButtonSegment(value: 7, label: Text('7 j')),
              ButtonSegment(value: 16, label: Text('16 j')),
            ],
            selected: {_selectedDays},
            onSelectionChanged: (s) =>
                setState(() => _selectedDays = s.first),
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: WidgetStateProperty.all(
                const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_selectedDays == 1)
            _buildHourlyView(theme)
          else
            _buildDailyView(theme),
        ],
      ),
    );
  }

  Widget _buildHourlyView(ThemeData theme) {
    final scoring = ScoringService();
    final allScores = scoring.computeHourly(widget.weather, widget.site);
    final data = <({HourlyWeather hour, CCSResult score})>[];

    for (var i = 0; i < widget.weather.hourly.length; i++) {
      final hour = widget.weather.hourly[i];
      if (hour.time.isBefore(
        widget.evaluationTime.subtract(const Duration(hours: 1)),
      )) {
        continue;
      }
      if (hour.time.isAfter(
        widget.evaluationTime.add(const Duration(hours: 24)),
      )) {
        break;
      }
      if (i < allScores.length) {
        data.add((hour: hour, score: allScores[i]));
      }
    }

    if (data.isEmpty) {
      return const SizedBox.shrink();
    }

    final bestCCS = data
        .map((d) => d.score.ccs)
        .reduce((a, b) => a > b ? a : b);
    final mutedColor = theme.textTheme.bodySmall?.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              SizedBox(
                width: 38,
                child: Text('Heure', style: TextStyle(color: mutedColor, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 26),
              SizedBox(
                width: 38,
                child: Text('Temp', style: TextStyle(color: mutedColor, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              SizedBox(
                width: 44,
                child: Text('Pluie', style: TextStyle(color: mutedColor, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              Expanded(
                child: Text('Vent', style: TextStyle(color: mutedColor, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              SizedBox(
                width: 34,
                child: Text('UV', style: TextStyle(color: mutedColor, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 4),
              Text('CCS', style: TextStyle(color: mutedColor, fontSize: 10, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        Divider(height: 1, color: theme.colorScheme.outline.withValues(alpha: 0.5)),
        for (final d in data)
          _HourRow(
            hour: d.hour,
            score: d.score,
            isBest: bestCCS > 0 && d.score.ccs == bestCCS,
          ),
      ],
    );
  }

  Widget _buildDailyView(ThemeData theme) {
    final forecasts = ScoringService().computeDailyForecast(
      widget.weather,
      widget.site,
      _selectedDays,
    );

    if (forecasts.isEmpty) {
      return const SizedBox.shrink();
    }

    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final hasLowConfidence = forecasts.any((f) => f.isLowConfidence);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasLowConfidence) ...[
          Text(
            'Au-delà de J+7, prévisions indicatives',
            style: TextStyle(
              color: theme.textTheme.bodySmall?.color,
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                child: Text('Jour', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 30), // icône (20) + gap (10)
              SizedBox(
                width: 60,
                child: Text('Temp', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              SizedBox(
                width: 42,
                child: Text('Pluie', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              Flexible(
                child: Text('Vent', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 34,
                child: Text('UV', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 4),
              Text('CCS', style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 10, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        Divider(height: 1, color: theme.colorScheme.outline.withValues(alpha: 0.5)),
        for (var i = 0; i < forecasts.length; i++) ...[
          if (i > 0)
            Divider(height: 1, color: theme.colorScheme.outline.withValues(alpha: 0.2)),
          _DayRow(
            result: forecasts[i],
            isToday: _isSameDay(forecasts[i].date, todayDate),
            onTap: () => _showDayDetail(context, forecasts[i]),
          ),
        ],
      ],
    );
  }

  void _showDayDetail(BuildContext context, DailyForecastResult result) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _DayDetailSheet(
        result: result,
        weather: widget.weather,
        site: widget.site,
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.result,
    required this.isToday,
    required this.onTap,
  });

  final DailyForecastResult result;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratingColor = getRatingColor(result.rating);
    final mutedColor = theme.textTheme.bodySmall?.color;
    final rainColor = result.precipProbMax > 40
        ? const Color(0xFF2468B0)
        : mutedColor;

    return Opacity(
      opacity: result.isLowConfidence ? 0.6 : 1.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          color: isToday ? ratingColor.withValues(alpha: 0.06) : null,
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
            // Jour + date
            SizedBox(
              width: 56,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isToday ? 'Auj.' : _dayAbbrev(result.date),
                    style: TextStyle(
                      color: isToday
                          ? ratingColor
                          : theme.colorScheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${result.date.day}/${result.date.month}',
                    style: TextStyle(color: mutedColor, fontSize: 10),
                  ),
                ],
              ),
            ),
            // Icône météo
            Icon(_weatherIcon(), size: 20, color: theme.colorScheme.onSurface),
            const SizedBox(width: 10),
            // Températures max / min
            SizedBox(
              width: 60,
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${result.tempMax.round()}°',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: ' / ${result.tempMin.round()}°',
                      style: TextStyle(color: mutedColor, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            // Pluie
            SizedBox(
              width: 42,
              child: Row(
                children: [
                  Icon(Icons.water_drop, size: 10, color: rainColor),
                  const SizedBox(width: 2),
                  Text(
                    '${result.precipProbMax.round()}%',
                    style: TextStyle(
                      color: rainColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // Vent
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.air, size: 13, color: mutedColor),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      '${result.windSpeed.round()} km/h',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // UV
            SizedBox(
              width: 34,
              child: Row(
                children: [
                  Icon(Icons.wb_sunny, size: 10, color: _uvColor(result.uvIndex)),
                  const SizedBox(width: 2),
                  Text(
                    result.uvIndex.round().toString(),
                    style: TextStyle(
                      color: _uvColor(result.uvIndex),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            // Badge CCS
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: ratingColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                result.ccs.toStringAsFixed(1),
                style: TextStyle(
                  color: ratingColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: theme.textTheme.bodySmall?.color,
            ),
          ],
        ),
      ),
    ),
    );
  }

  String _dayAbbrev(DateTime date) {
    const days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
    return days[(date.weekday - 1) % 7];
  }

  IconData _weatherIcon() {
    if (result.thunderstormRisk) return Icons.thunderstorm;
    if (result.precipProbMax > 60) return Icons.shower;
    if (result.precipProbMax > 30) return Icons.cloud;
    return Icons.wb_sunny;
  }

  Color _uvColor(double uv) {
    if (uv >= 8) return const Color(0xFFE53935);
    if (uv >= 6) return const Color(0xFFFF9800);
    if (uv >= 3) return const Color(0xFFF9A825);
    return const Color(0xFF43A047);
  }
}

class _DayDetailSheet extends StatelessWidget {
  const _DayDetailSheet({
    required this.result,
    required this.weather,
    required this.site,
  });

  final DailyForecastResult result;
  final WeatherData weather;
  final Site site;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scoring = ScoringService();
    final allScores = scoring.computeHourly(weather, site);

    final dayData = <({HourlyWeather hour, CCSResult score})>[];
    for (var i = 0; i < weather.hourly.length; i++) {
      final h = weather.hourly[i];
      if (_sameDay(h.time, result.date) &&
          h.time.hour >= 7 &&
          h.time.hour <= 20 &&
          i < allScores.length) {
        dayData.add((hour: h, score: allScores[i]));
      }
    }

    final bestCCS = dayData.isEmpty
        ? 0.0
        : dayData
              .map((d) => d.score.ccs)
              .reduce((a, b) => a > b ? a : b);
    final ratingColor = getRatingColor(result.rating);
    final mutedColor = theme.textTheme.bodySmall?.color;

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.88,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            // En-tête
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _dayFullName(result.date),
                        style: TextStyle(
                          color: theme.colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${result.date.day}/${result.date.month}  —  '
                        '${result.tempMin.round()}° / ${result.tempMax.round()}°',
                        style: TextStyle(color: mutedColor, fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: ratingColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Meilleur ${bestCCS.toStringAsFixed(1)}/10',
                      style: TextStyle(
                        color: ratingColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: theme.colorScheme.outline),
            const SizedBox(height: 4),
            // En-têtes colonnes
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 38,
                    child: Text(
                      'Heure',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 26),
                  SizedBox(
                    width: 38,
                    child: Text(
                      'Temp',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      'Pluie',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Vent',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 34,
                    child: Text(
                      'UV',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'CCS',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // Lignes horaires
            for (final d in dayData)
              _HourRow(
                hour: d.hour,
                score: d.score,
                isBest: bestCCS > 0 && d.score.ccs == bestCCS,
              ),
          ],
        );
      },
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dayFullName(DateTime date) {
    const days = [
      'Lundi',
      'Mardi',
      'Mercredi',
      'Jeudi',
      'Vendredi',
      'Samedi',
      'Dimanche',
    ];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(date.year, date.month, date.day);
    if (d == today) return "Aujourd'hui";
    if (d == today.add(const Duration(days: 1))) return 'Demain';
    return days[(date.weekday - 1) % 7];
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({
    required this.hour,
    required this.score,
    required this.isBest,
  });

  final HourlyWeather hour;
  final CCSResult score;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratingColor = getRatingColor(score.rating);
    final mutedColor = theme.textTheme.bodySmall?.color;
    final rainColor = hour.precipitationProbability > 40
        ? const Color(0xFF2468B0)
        : mutedColor;

    return Container(
      color: isBest ? ratingColor.withValues(alpha: 0.08) : null,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Text(
              '${hour.time.hour.toString().padLeft(2, '0')}h',
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 13,
                fontWeight: isBest ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Icon(_weatherIcon(), size: 18, color: theme.colorScheme.onSurface),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            child: Text(
              '${hour.temperature.round()}°',
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 44,
            child: Row(
              children: [
                Icon(Icons.water_drop, size: 10, color: rainColor),
                const SizedBox(width: 2),
                Text(
                  '${hour.precipitationProbability.round()}%',
                  style: TextStyle(
                    color: rainColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.air, size: 12, color: mutedColor),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    '${hour.windSpeed.round()} km/h',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 34,
            child: Row(
              children: [
                Icon(Icons.wb_sunny, size: 10, color: _uvColor(hour.uvIndex)),
                const SizedBox(width: 2),
                Text(
                  hour.uvIndex.round().toString(),
                  style: TextStyle(
                    color: _uvColor(hour.uvIndex),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: ratingColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              score.ccs.toStringAsFixed(1),
              style: TextStyle(
                color: ratingColor,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _weatherIcon() {
    if (hour.thunderstormProbability > 30) return Icons.thunderstorm;
    if (hour.precipitationProbability > 60) return Icons.shower;
    if (hour.precipitationProbability > 30) return Icons.cloud;
    if (hour.directRadiation > 400) return Icons.wb_sunny;
    return Icons.cloud_queue;
  }

  Color _uvColor(double uv) {
    if (uv >= 8) return const Color(0xFFE53935);
    if (uv >= 6) return const Color(0xFFFF9800);
    if (uv >= 3) return const Color(0xFFF9A825);
    return const Color(0xFF43A047);
  }
}

class _ScoreBreakdownCard extends StatelessWidget {
  const _ScoreBreakdownCard({
    required this.site,
    required this.weather,
    required this.score,
  });

  final Site site;
  final WeatherData weather;
  final CCSResult score;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scoring = ScoringService();
    final solar = const SolarCalculator();
    final now = score.evaluatedAt;

    final dewPoint = scoring.dewPoint(weather.temperature, weather.humidity);
    final dewGap = weather.temperature - dewPoint;
    final sunFactor = scoring.wallSunExposureFactor(site, now);
    final effectiveWallRadiation = scoring.effectiveWallRadiation(
      weather,
      site,
      now,
    );
    final rockTemp = scoring.estimateRockTemperature(weather, site, now);
    final rawTempScore = scoring.scoreFrictionTemp(rockTemp);
    final rawHumidityScore = scoring.scoreFrictionHumidity(weather.humidity);
    final clampedForCondensation = dewGap < 3;
    final effectiveTempScore = clampedForCondensation
        ? rawTempScore.clamp(0, 2).toDouble()
        : rawTempScore;
    final effectiveHumidityScore = clampedForCondensation
        ? rawHumidityScore.clamp(0, 2).toDouble()
        : rawHumidityScore;

    final effectiveRain =
        weather.precipitation24h * 0.7 + weather.precipitation48h * 0.3;
    final inclinationFactor = scoring.kInclination(site.wallAngle);
    final orientationFactor = scoring.kOrientation(site.primaryAzimuth);
    final evaporation = scoring.evaporationRate(
      weather.temperature,
      dewPoint,
      weather.windSpeed,
    );
    final dryingTime = effectiveRain <= 0
        ? 0.0
        : (effectiveRain *
                  _rockFactor(site.rockType) *
                  (1 / inclinationFactor)) /
              (orientationFactor * evaporation);

    final sunHours = solar.wallSunHours(
      site.primaryAzimuth,
      site.latitude,
      site.longitude,
      now,
    );
    final feltTemp = scoring.windChill(weather.temperature, weather.windSpeed);
    final thermalScore = scoring.scoreThermal(feltTemp);
    final windScore = scoring.scoreWind(weather.windSpeed, site.windExposure);
    final sunScore = scoring.scoreSun(sunHours, weather.temperature);
    final rainScore = scoring.scoreRain(weather.precipitationProbability);
    final amplitudeScore = scoring.scoreThermalAmplitude(
      weather.tempMax,
      weather.tempMin,
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        iconColor: theme.textTheme.bodySmall?.color,
        collapsedIconColor: theme.textTheme.bodySmall?.color,
        title: Text(
          'Detail du calcul',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Comprendre le score global et l adherence',
          style: TextStyle(
            color: theme.textTheme.bodySmall?.color,
            fontSize: 12,
          ),
        ),
        children: [
          _SectionTitle(
            text:
                'CCS = 35% secheresse + 30% adherence + 20% confort + 15% stabilite',
          ),
          const SizedBox(height: 10),
          _ContributionRow(
            label: 'Secheresse',
            value: score.rdi,
            weight: 0.35,
            note: effectiveRain <= 0
                ? 'Pas de pluie recente'
                : 'Pluie efficace ${effectiveRain.toStringAsFixed(1)} mm',
          ),
          _ContributionRow(
            label: 'Adherence',
            value: score.fi,
            weight: 0.30,
            note: clampedForCondensation
                ? 'Condensation probable'
                : 'Rocher ${rockTemp.toStringAsFixed(1)}°',
          ),
          _ContributionRow(
            label: 'Confort',
            value: score.ci,
            weight: 0.20,
            note: 'Ressenti ${feltTemp.toStringAsFixed(1)}°',
          ),
          _ContributionRow(
            label: 'Stabilite',
            value: score.si,
            weight: 0.15,
            note:
                'Pluie ${weather.precipitationProbability.round()}% · amplitude ${(weather.tempMax - weather.tempMin).round()}°',
          ),
          const SizedBox(height: 16),
          const _SectionTitle(text: 'Pourquoi l adherence peut etre basse'),
          const SizedBox(height: 10),
          _MetricLine(
            label: 'Temperature du rocher estimee',
            value:
                '${rockTemp.toStringAsFixed(1)}° (air ${weather.temperature.toStringAsFixed(1)}° + rayonnement utile lisse ${effectiveWallRadiation.round()} W/m²)',
          ),
          _MetricLine(
            label: 'Soleil sur la paroi',
            value:
                'Instantane ${(sunFactor * 100).round()}% sur ${weather.directRadiation.round()} W/m², avec inertie sur 4 h',
          ),
          _MetricLine(
            label: 'Score temperature',
            value:
                '${rawTempScore.toStringAsFixed(1)}/10${clampedForCondensation ? ' puis limite a ${effectiveTempScore.toStringAsFixed(1)}/10' : ''}',
          ),
          _MetricLine(
            label: 'Score humidite',
            value:
                '${rawHumidityScore.toStringAsFixed(1)}/10${clampedForCondensation ? ' puis limite a ${effectiveHumidityScore.toStringAsFixed(1)}/10' : ''}',
          ),
          _MetricLine(
            label: 'Point de rosee',
            value:
                '${dewPoint.toStringAsFixed(1)}° · ecart air-rosee ${dewGap.toStringAsFixed(1)}°',
          ),
          if (clampedForCondensation)
            const _WarningLine(
              text:
                  'L ecart air-rosee est inferieur a 3°. Le modele limite fortement l adherence a cause du risque de condensation.',
            ),
          if (!clampedForCondensation && weather.humidity >= 80)
            const _WarningLine(
              text:
                  'L humidite reste elevee. Meme sans pluie, elle tire le score d adherence vers le bas.',
            ),
          if (!clampedForCondensation && rockTemp >= 24)
            const _WarningLine(
              text:
                  'Le rocher estime est assez chaud. Le score d adherence baisse quand la temperature du rocher s eloigne de la zone optimale.',
            ),
          const SizedBox(height: 16),
          const _SectionTitle(text: 'Autres facteurs du modele'),
          const SizedBox(height: 10),
          _MetricLine(
            label: 'Secheresse',
            value:
                'Pluie efficace ${effectiveRain.toStringAsFixed(1)} mm · evaporation ${evaporation.toStringAsFixed(2)} · temps de sechage ${dryingTime.toStringAsFixed(1)} h',
          ),
          _MetricLine(
            label: 'Confort',
            value:
                'Thermique ${thermalScore.toStringAsFixed(1)} · vent ${windScore.toStringAsFixed(1)} · soleil ${sunScore.toStringAsFixed(1)} (${sunHours.toStringAsFixed(1)} h de soleil)',
          ),
          _MetricLine(
            label: 'Stabilite',
            value:
                'Risque pluie ${rainScore.toStringAsFixed(1)} · amplitude ${amplitudeScore.toStringAsFixed(1)}',
          ),
        ],
      ),
    );
  }

  double _rockFactor(String rockType) {
    switch (rockType) {
      case 'limestone':
        return 1.3;
      case 'granite':
        return 0.7;
      case 'sandstone':
        return 1.5;
      case 'gneiss':
        return 1.0;
      case 'basalt':
        return 0.8;
      default:
        return 1.0;
    }
  }
}


class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ContributionRow extends StatelessWidget {
  const _ContributionRow({
    required this.label,
    required this.value,
    required this.weight,
    required this.note,
  });

  final String label;
  final double value;
  final double weight;
  final String note;

  @override
  Widget build(BuildContext context) {
    final contribution = value * weight;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '$label ${value.toStringAsFixed(1)}/10 x ${(weight * 100).round()}%',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '+${contribution.toStringAsFixed(1)}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            note,
            style: TextStyle(
              color: Theme.of(context).textTheme.bodySmall?.color,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarningLine extends StatelessWidget {
  const _WarningLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFC86018).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFC86018).withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
