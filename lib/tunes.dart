// Made by tools/make_music.py: original tunes, free to use in any video.

class Tune {
  final String id, name, group;
  final int ms;
  const Tune(this.id, this.name, this.group, this.ms);
}

const tunes = <Tune>[
  Tune('pandaga', 'Pandaga', 'Festival', 34727),
  Tune('deepavali', 'Deepavali', 'Festival', 38928),
  Tune('birthday', 'Birthday song', 'Birthday', 37214),
  Tune('party', 'Birthday party', 'Birthday', 35250),
  Tune('prema', 'Prema', 'Love', 59666),
  Tune('manasu', 'Manasu', 'Love', 51571),
  Tune('gudi', 'Gudi gantalu', 'Devotional', 58763),
  Tune('udayam', 'Udayam', 'Devotional', 49363),
  Tune('pelli', 'Pelli sannai', 'Wedding', 41730),
  Tune('muhurtham', 'Muhurtham', 'Wedding', 32909),
  Tune('kalyanam', 'Veena kalyanam', 'Wedding', 47347),
  Tune('talambralu', 'Talambralu', 'Wedding', 45500),
  Tune('sangeet', 'Sangeet', 'Wedding', 36909),
  Tune('santosham', 'Santosham', 'Happy', 38110),
  Tune('gnapakam', 'Gnapakam', 'Emotional', 54322),
  Tune('palle', 'Palle pata', 'Folk', 35785),
];
