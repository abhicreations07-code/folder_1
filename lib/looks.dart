// Made by tools/make_looks.py

class FilterDef {
  final String id, name, group;
  final List<double> v;
  const FilterDef(this.id, this.name, this.group, this.v);
}

const filters = <FilterDef>[
  FilterDef('vivid', 'Vivid', 'Popular', [1.32, 1.1, 0.01, 0.05, 0.0, 0.0, 0.96, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
  FilterDef('clear', 'Clear', 'Popular', [1.12, 1.08, 0.03, -0.12, 0.0, 0.0, 0.92, 0.0, 0.0, 0.01, 0.01, 0.01, 0.02, 0.0, 0.0, 0.0]),
  FilterDef('golden', 'Golden', 'Popular', [1.12, 1.06, 0.01, 0.55, 0.1, 0.03, 0.97, 0.03, 0.01, -0.03, 0.05, 0.02, -0.05, 0.1, 0.0, 0.0]),
  FilterDef('teal', 'Teal orange', 'Cinema', [1.18, 1.14, 0.0, 0.12, 0.0, 0.02, 1.0, -0.05, 0.03, 0.07, 0.09, 0.02, -0.07, 0.18, 0.0, 0.0]),
  FilterDef('movie', 'Movie', 'Cinema', [0.92, 1.18, -0.01, -0.1, -0.1, 0.04, 1.05, -0.02, 0.03, 0.05, 0.04, 0.03, -0.02, 0.3, 0.02, 0.0]),
  FilterDef('noir', 'Noir', 'Cinema', [0.0, 1.35, -0.02, 0.0, 0.0, 0.01, 1.08, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.45, 0.05, 0.0]),
  FilterDef('dusk', 'Dusk', 'Cinema', [1.0, 1.06, -0.02, -0.15, 0.5, 0.05, 1.03, 0.05, -0.02, 0.09, 0.07, 0.0, 0.02, 0.25, 0.0, 0.0]),
  FilterDef('green', 'Matrix', 'Cinema', [0.75, 1.18, -0.01, -0.05, -0.7, 0.02, 1.04, -0.03, 0.06, 0.0, -0.02, 0.05, -0.03, 0.3, 0.02, 0.0]),
  FilterDef('portrait', 'Portrait', 'Skin', [1.05, 1.02, 0.03, 0.18, 0.12, 0.03, 0.92, 0.02, 0.01, 0.01, 0.03, 0.01, 0.0, 0.0, 0.0, 0.0]),
  FilterDef('soft', 'Soft', 'Skin', [0.95, 0.9, 0.04, 0.12, 0.15, 0.1, 0.93, 0.02, 0.01, 0.03, 0.02, 0.01, 0.01, 0.0, 0.0, 0.0]),
  FilterDef('rose', 'Rose', 'Skin', [1.05, 1.0, 0.02, 0.1, 0.45, 0.06, 0.95, 0.05, 0.0, 0.03, 0.04, 0.0, 0.02, 0.0, 0.0, 0.0]),
  FilterDef('peach', 'Peach', 'Skin', [1.08, 0.98, 0.02, 0.42, 0.2, 0.07, 0.94, 0.05, 0.02, 0.0, 0.04, 0.02, -0.01, 0.0, 0.0, 0.0]),
  FilterDef('film', 'Film', 'Vintage', [0.86, 1.02, 0.0, 0.2, -0.1, 0.13, 1.0, 0.0, 0.02, 0.05, 0.05, 0.03, -0.04, 0.2, 0.05, 0.0]),
  FilterDef('retro', 'Retro', 'Vintage', [0.78, 0.98, 0.01, 0.5, 0.05, 0.16, 1.0, 0.06, 0.01, 0.03, 0.03, 0.03, -0.08, 0.22, 0.05, 0.0]),
  FilterDef('faded', 'Faded', 'Vintage', [0.65, 0.92, 0.02, 0.05, 0.0, 0.2, 1.0, 0.02, 0.02, 0.05, 0.02, 0.01, -0.01, 0.1, 0.03, 0.0]),
  FilterDef('sepia', 'Sepia', 'Vintage', [0.25, 1.05, 0.0, 0.75, 0.1, 0.08, 1.0, 0.04, 0.01, -0.03, 0.06, 0.03, -0.05, 0.25, 0.04, 0.0]),
  FilterDef('bw', 'B and W', 'Mono', [0.0, 1.1, 0.01, 0.0, 0.0, 0.0, 0.98, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
  FilterDef('silver', 'Silver', 'Mono', [0.0, 0.95, 0.05, 0.0, 0.0, 0.12, 0.92, 0.0, 0.01, 0.03, 0.0, 0.0, 0.01, 0.0, 0.03, 0.0]),
  FilterDef('ink', 'Blue ink', 'Mono', [0.0, 1.15, 0.0, 0.0, 0.0, 0.05, 1.0, 0.0, 0.03, 0.12, 0.02, 0.03, 0.0, 0.2, 0.0, 0.0]),
  FilterDef('nature', 'Nature', 'Scene', [1.28, 1.06, 0.01, 0.05, -0.35, 0.0, 0.97, -0.01, 0.02, 0.0, 0.01, 0.02, 0.0, 0.0, 0.0, 0.0]),
  FilterDef('ocean', 'Ocean', 'Scene', [1.15, 1.08, 0.01, -0.5, -0.1, 0.02, 0.97, -0.03, 0.02, 0.06, 0.0, 0.01, 0.02, 0.05, 0.0, 0.0]),
  FilterDef('food', 'Food', 'Scene', [1.3, 1.06, 0.02, 0.3, 0.05, 0.0, 0.93, 0.02, 0.0, 0.0, 0.03, 0.01, -0.01, 0.0, 0.0, 0.0]),
  FilterDef('night', 'Night', 'Scene', [1.1, 1.12, 0.0, -0.35, 0.25, 0.03, 0.86, -0.01, 0.0, 0.09, 0.03, 0.0, 0.03, 0.15, 0.0, 0.0]),
  FilterDef('snow', 'Snow', 'Scene', [0.9, 1.02, 0.05, -0.3, 0.05, 0.04, 0.9, 0.0, 0.01, 0.03, 0.0, 0.01, 0.03, 0.0, 0.0, 0.0]),
];

class FxDef {
  final int id;
  final String name, group;
  const FxDef(this.id, this.name, this.group);
}

const effects = <FxDef>[
  FxDef(1, 'Blur', 'Basic'),
  FxDef(15, 'Glow', 'Basic'),
  FxDef(17, 'Zoom blur', 'Basic'),
  FxDef(14, 'Lens', 'Basic'),
  FxDef(24, 'Cinema bars', 'Basic'),
  FxDef(9, 'Mosaic', 'Basic'),
  FxDef(5, 'Shake', 'Motion'),
  FxDef(6, 'Beat zoom', 'Motion'),
  FxDef(20, 'Strobe', 'Motion'),
  FxDef(13, 'Wave', 'Motion'),
  FxDef(2, 'Glitch', 'Retro'),
  FxDef(7, 'RGB split', 'Retro'),
  FxDef(3, 'VHS', 'Retro'),
  FxDef(18, 'Old film', 'Retro'),
  FxDef(4, 'Grain', 'Retro'),
  FxDef(16, 'Neon', 'Retro'),
  FxDef(19, 'Light leak', 'Light'),
  FxDef(22, 'Bokeh', 'Light'),
  FxDef(21, 'Snow', 'Light'),
  FxDef(23, 'Rain', 'Light'),
  FxDef(36, 'Dust', 'Particles'),
  FxDef(29, 'Gold dust', 'Particles'),
  FxDef(32, 'Embers', 'Particles'),
  FxDef(38, 'Stars', 'Particles'),
  FxDef(41, 'Star speed', 'Particles'),
  FxDef(31, 'Bubbles', 'Particles'),
  FxDef(37, 'Smoke', 'Smoke'),
  FxDef(34, 'Fog', 'Smoke'),
  FxDef(39, 'Colour smoke', 'Smoke'),
  FxDef(33, 'Lightning', 'Smoke'),
  FxDef(40, 'Sun rays', 'Smoke'),
  FxDef(25, 'Hearts', 'Festive'),
  FxDef(26, 'Confetti', 'Festive'),
  FxDef(28, 'Fireworks', 'Festive'),
  FxDef(27, 'Sparkles', 'Festive'),
  FxDef(30, 'Petals', 'Festive'),
  FxDef(42, 'Marigold', 'Festive'),
  FxDef(35, 'Neon frame', 'Festive'),
  FxDef(8, 'Mirror', 'Split'),
  FxDef(10, 'Four', 'Split'),
  FxDef(11, 'Three', 'Split'),
  FxDef(12, 'Kaleido', 'Split'),
];
