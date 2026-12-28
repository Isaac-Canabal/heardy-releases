import '../skin_strings.dart';

/// Textos propios de Noir. Los compartidos siguen en los arb.
abstract final class NoirStrings {
  static const name = SkinText('Noir', 'Noir');
  static const tagline = SkinText('Negro, carmesí y un vinilo girando.', 'Black, crimson and a spinning record.');

  // Navegación
  static const home = SkinText('Inicio', 'Home');
  static const explore = SkinText('Explorar', 'Explore');
  static const library = SkinText('Biblioteca', 'Library');
  static const statistics = SkinText('Estadísticas', 'Statistics');
  static const settings = SkinText('Ajustes', 'Settings');
  static const notifications = SkinText('Notificaciones', 'Notifications');
  static const history = SkinText('Historial', 'History');
  static const friends = SkinText('Amigos', 'Friends');
  static const smartLists = SkinText('Listas inteligentes', 'Smart lists');
  static const mixes = SkinText('Mixes', 'Mixes');
  static const mixer = SkinText('Heardy Mixer', 'Heardy Mixer');
  static const equalizer = SkinText('Ecualizador', 'Equalizer');
  static const add = SkinText('Añadir música', 'Add music');
  static const inbox = SkinText('Bandeja', 'Inbox');

  // Inicio
  static const motto = SkinText('TU MÚSICA VIVE AQUÍ', 'YOUR MUSIC LIVES HERE');
  static const discover = SkinText('Descubre\nalgo ', 'Discover\nsomething ');
  static const discoverAccent = SkinText('nuevo', 'new');
  static const discoverBody =
      SkinText('Para cada momento,\ncon o sin conexión.', 'For every moment,\nonline or offline.');
  static const searchHint = SkinText('Buscar canciones o artistas', 'Search songs or artists');
  static const customizeHome = SkinText('Elegir qué se ve en Inicio', 'Choose what Home shows');
  static const forYou = SkinText('Para ti', 'For you');
  static const recent = SkinText('Escuchado hace poco', 'Recently played');
  static const featured = SkinText('Playlist destacada', 'Featured playlist');
  static const featuredKicker = SkinText('PARA HOY', 'FOR TODAY');
  static const seeAll = SkinText('Ver todo', 'See all');
  static const play = SkinText('Reproducir {name}', 'Play {name}');
  static const playShort = SkinText('Reproducir', 'Play');
  static const options = SkinText('Opciones de {name}', 'Options for {name}');
  static const more = SkinText('Más opciones', 'More options');
  static const emptyHome = SkinText('Aquí aparecerá tu música', 'Your music will show up here');
  static const emptyHomeBody = SkinText('Añade canciones con un enlace, desde Explorar o desde tu carpeta.',
      'Add songs with a link, from Explore or from your folder.');

  // Biblioteca
  static const yours = SkinText('Tus\n', 'Your\n');
  static const playlistsWord = SkinText('playlists', 'playlists');
  static const libraryBody = SkinText('Ordenadas a tu manera,\nsiempre contigo.', 'Arranged your way,\nalways with you.');
  static const playlists = SkinText('Playlists', 'Playlists');
  static const artists = SkinText('Artistas', 'Artists');
  static const artistSongs = SkinText('{n} canciones', '{n} songs');
  static const artistSong = SkinText('1 canción', '1 song');
  static const noArtists = SkinText('Aún no hay artistas', 'No artists yet');
  static const noArtistsBody =
      SkinText('Aparecerán con las canciones que añadas.', 'They will show up with the songs you add.');
  static const openMixes = SkinText('Mis mixes', 'My mixes');
  static const openMixesBody =
      SkinText('Escucha, comparte o guarda los que ya hiciste.', 'Play, share or save the ones you made.');
  static const openMixer = SkinText('Crear un mix', 'Create a mix');
  static const openMixerBody = SkinText('Une dos canciones con Heardy Mixer.', 'Blend two songs with Heardy Mixer.');
  static const smartListsBody = SkinText('Las más escuchadas, las olvidadas y más.', 'Most played, forgotten and more.');
  static const searchPlaylists = SkinText('Buscar en tus playlists', 'Search your playlists');

  // Explorar y búsqueda
  static const whatPlays = SkinText('Lo que\n', 'What is\n');
  static const whatPlaysAccent = SkinText('suena', 'playing');
  static const findWord = SkinText('Busca ', 'Search ');
  static const findAccent = SkinText('algo', 'anything');
  static const refresh = SkinText('Actualizar', 'Refresh');
  static const clear = SkinText('Borrar', 'Clear');

  // Añadir y bandeja
  static const addWord = SkinText('Añade\n', 'Add\n');
  static const addAccent = SkinText('música', 'music');
  static const analyze = SkinText('Buscar el enlace', 'Look up the link');
  static const addBody = SkinText('Pega el enlace de una canción o de una lista.', 'Paste the link of a song or a list.');
  static const inboxWord = SkinText('Por\n', 'To be\n');
  static const inboxAccent = SkinText('ordenar', 'sorted');

  // Playlist y reproductor
  static const shuffle = SkinText('Aleatorio', 'Shuffle');
  static const listenOptions = SkinText('Opciones de la playlist', 'Playlist options');
  static const playingFrom = SkinText('SUENA DESDE', 'PLAYING FROM');
  static const closePlayer = SkinText('Cerrar el reproductor', 'Close the player');
  static const previous = SkinText('Anterior', 'Previous');
  static const next = SkinText('Siguiente', 'Next');
  static const pause = SkinText('Pausar', 'Pause');
  static const mix = SkinText('Mezclar', 'Mix');
  static const nothing = SkinText('Silencio', 'Silence');
  static const nothingBody =
      SkinText('Elige una canción y el disco empezará a girar.', 'Pick a song and the record will start spinning.');
  static const record = SkinText('Disco', 'Record');
  static const showPanel = SkinText('Mostrar lo que suena', 'Show now playing');
  static const hidePanel = SkinText('Ocultar lo que suena', 'Hide now playing');

  // Estadísticas
  static const your = SkinText('Tu ', 'Your ');
  static const listening = SkinText('escucha', 'listening');
  static const day = SkinText('día', 'day');

  // Opciones
  static const color = SkinText('Color', 'Colour');
  static const colorHint = SkinText('También cambia las ilustraciones.', 'It also changes the illustrations.');
  static const crimson = SkinText('Carmesí', 'Crimson');
  static const amber = SkinText('Ámbar', 'Amber');
  static const blue = SkinText('Azul', 'Blue');
  static const green = SkinText('Verde', 'Green');
  static const player = SkinText('Reproductor', 'Player');
  static const vinyl = SkinText('Vinilo', 'Vinyl');
  static const cover = SkinText('Portada', 'Cover');
  static const glow = SkinText('Resplandor', 'Glow');
  static const glowHint = SkinText('La luz alrededor del disco y los botones.', 'The light around the record and buttons.');
  static const tint = SkinText('Teñir portadas', 'Tint covers');
  static const tintHint =
      SkinText('Pinta tus portadas con el color elegido.', 'Paints your covers with the chosen colour.');
  static const homeSections = SkinText('En Inicio', 'On Home');

  // Guía
  static const tour = SkinText('Conoce Noir', 'Meet Noir');
  static const tourBody =
      SkinText('Dónde está cada cosa en este tema.', 'Where everything is in this theme.');
  static const gNav = SkinText(
      'Inicio, Explorar, Biblioteca y Estadísticas. Tu bandeja y tus mixes están dentro de Biblioteca.',
      'Home, Explore, Library and Statistics. Your inbox and your mixes live inside Library.');
  static const gSearch = SkinText('Busca aquí en tu música y en Internet. El botón de la derecha elige qué se ve en Inicio.',
      'Search your music and the Internet here. The button on the right chooses what Home shows.');
  static const gProfile = SkinText('Aquí están Ajustes, Amigos, Historial y las listas inteligentes.',
      'Settings, Friends, History and smart lists are here.');
  static const gTabs = SkinText('Cambia entre playlists, artistas, mixes y la bandeja de canciones sin ordenar.',
      'Switch between playlists, artists, mixes and the inbox of unsorted songs.');
  static const gAdd = SkinText('Crea una playlist o añade música con un enlace.', 'Create a playlist or add music with a link.');
  static const gDisc = SkinText(
      'El brazo recorre el disco según avanza la canción. Debajo tienes la letra, la cola y el resto de opciones.',
      'The arm crosses the record as the song goes on. Below are the lyrics, the queue and the other options.');
  static const gStats = SkinText('Toca una barra o arrastra el dedo para ver cada momento.',
      'Tap a bar or drag across the chart to read each moment.');
  static const gThemes = SkinText('Cambia aquí el color, el vinilo, el resplandor o el tema entero cuando quieras.',
      'Change the colour, the record, the glow or the whole theme here whenever you like.');
}
