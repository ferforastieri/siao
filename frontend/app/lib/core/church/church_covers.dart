String scriptureCoverAsset(String volumeId) {
  return switch (volumeId) {
    'ot' => 'assets/church-covers/scripture-ot.webp',
    'nt' => 'assets/church-covers/scripture-nt.webp',
    'bom' => 'assets/church-covers/scripture-bom.webp',
    'dc-testament' => 'assets/church-covers/scripture-dc.webp',
    'pgp' => 'assets/church-covers/scripture-pgp.webp',
    _ => 'assets/church-covers/scripture-bom.webp',
  };
}

String hymnCollectionCoverAsset(String collectionId) {
  return switch (collectionId) {
    'hymns-for-home-and-church' =>
      'assets/church-covers/music-home-church.webp',
    'childrens-songbook' => 'assets/church-covers/music-children.webp',
    _ => 'assets/church-covers/music-hymns.webp',
  };
}

String hymnCollectionLabel(String collectionId) {
  return switch (collectionId) {
    'hymns-for-home-and-church' => 'Casa e Igreja',
    'childrens-songbook' => 'Crianças',
    _ => 'Hinário',
  };
}
