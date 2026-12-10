import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/territorio/spot.dart';
import '../state/mappa_state.dart';
import 'strati_mappa.dart';

/// Piccola mappa ferma con il tratto di uno spot, per la sua scheda. Non si
/// trascina né si ingrandisce: toccandola si chiama [onTocco], che apre la
/// mappa grande centrata sullo spot. Usa lo stesso sfondo scelto per la
/// mappa grande. Va mostrata solo per spot con almeno un punto.
class MappaDelTratto extends ConsumerWidget {
  const MappaDelTratto({super.key, required this.spot, required this.onTocco});

  final Spot spot;
  final VoidCallback onTocco;

  static const altezza = 180.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sfondo = ref.watch(vistaMappaProvider).sfondo;
    final tessere = ref.watch(tessereAttiveProvider);
    final colori = Theme.of(context).colorScheme;
    final punti = spot.coordinate;
    final iniziale = inquadratura(punti, margine: 24);
    final crediti = sfondo == Sfondo.topografica ? '© OpenStreetMap · OpenTopoMap' : '© OpenStreetMap';

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: altezza,
        child: Stack(
          children: [
            IgnorePointer(
              child: FlutterMap(
                options: MapOptions(
                  initialCameraFit: iniziale.adatta,
                  initialCenter: iniziale.centro,
                  initialZoom: iniziale.zoom,
                  backgroundColor: coloreAttesaTessere,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  if (tessere) stratoSfondo(sfondo),
                  if (punti.length >= 2) PolylineLayer<Object>(polylines: [lineaSpot(punti, colori.primary)]),
                  if (punti.length == 1)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: latLng(punti.single),
                          width: 20,
                          height: 20,
                          child: Segnaposto(colore: colori.primary),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            // Tutta la mappa è un pulsante.
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: onTocco),
              ),
            ),
            // Crediti richiesti dalle licenze delle tessere.
            Positioned(
              left: 6,
              bottom: 6,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    child: Text(crediti, style: const TextStyle(fontSize: 10, color: Colors.black87)),
                  ),
                ),
              ),
            ),
            const Positioned(
              right: 8,
              bottom: 8,
              child: IgnorePointer(
                child: Chip(
                  avatar: Icon(Icons.open_in_full, size: 16),
                  label: Text('Apri sulla mappa'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
