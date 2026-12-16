/// Official cover art fetched from churchofjesuschrist.org.
///
/// Scripture covers come from the tiles on `/study/scriptures?lang=por` and
/// music collection covers from the official collection cards on
/// `/media/music/songs?lang=por` / `/study/music`.
String scriptureCoverAsset(String volumeId) {
  return switch (volumeId) {
    'ot' => 'assets/church-covers/scripture-ot.jpg',
    'nt' => 'assets/church-covers/scripture-nt.jpg',
    'bom' => 'assets/church-covers/scripture-bom.jpg',
    'dc-testament' => 'assets/church-covers/scripture-dc.jpg',
    'pgp' => 'assets/church-covers/scripture-pgp.jpg',
    _ => 'assets/church-covers/scripture-bom.jpg',
  };
}

String hymnCollectionCoverAsset(String collectionId) {
  return switch (collectionId) {
    'hymns-for-home-and-church' => 'assets/church-covers/music-home-church.jpg',
    'childrens-songbook' => 'assets/church-covers/music-children.jpg',
    _ => 'assets/church-covers/music-hymns.jpg',
  };
}

String hymnCollectionLabel(String collectionId) {
  return switch (collectionId) {
    'hymns-for-home-and-church' => 'Casa e Igreja',
    'childrens-songbook' => 'Crianças',
    _ => 'Hinário',
  };
}
