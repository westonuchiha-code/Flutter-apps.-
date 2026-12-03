import 'package:character_kit/facet.dart' show FacetLook;
import 'package:engine3d/engine3d.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ride_kit/ride_kit.dart';

import '../subject.dart';
import 'ride_render.dart';

/// A ride (a skateboard; later a bike, a motor scooter) as an
/// [EditSubject]: ride_kit's rules and models behind the creator's
/// common questions. (Its pages are in ride_tabs.dart, its screen in
/// ride_home.dart.)
class RideSubject extends EditSubject<ItemDesign> {
  const RideSubject(this.factory);
  final RideFactory factory;

  @override
  String get kind => ItemDesign.kind;
  @override
  String get label => 'Ride';
  @override
  IconData get icon => Icons.skateboarding;
  @override
  ItemDesign get start => RideKit.repair(skateboardType.start);
  @override
  List<String> validate(ItemDesign d) => RideKit.validate(d);
  @override
  ItemDesign repair(ItemDesign d) => RideKit.repair(d);
  @override
  ItemDesign shuffle(ItemDesign d, String? area, int seed) =>
      RideKit.shuffle(d, area, seed);
  @override
  Map<String, Object?> toJson(ItemDesign d) => d.toJson();
  @override
  ItemDesign fromJson(Object? json) => ItemDesign.fromJson(json);
  @override
  String nameOf(ItemDesign d) => d.name;
  @override
  Future<Object> buildModel(ItemDesign d, FacetLook look) =>
      factory.build(d, look);
  @override
  Future<SubjectView> show(Object model) async =>
      _RideView(await instantiateRide(model as RideModel));
}

class _RideView extends SubjectView {
  _RideView(this.ride);
  final Ride ride;

  @override
  Node get root => ride.root;

  /// (A view that only has a height to look at: see [target] for the
  /// whole point.)
  @override
  ({double y, double span, double pitch, double yaw}) shot(String framing) {
    final s = ride.shot(framing);
    return (y: s.target.y, span: s.span, pitch: s.pitch, yaw: s.yaw);
  }

  /// Where the shot called [framing] looks at.
  Vector3 target(String framing) => ride.shot(framing).target;

  @override
  void animate(double time, double dt) => ride.animate(time);

  @override
  void dispose() => ride.dispose();
}
