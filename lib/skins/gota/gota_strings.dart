import '../skin_strings.dart';

/// Textos propios de Gota. Los compartidos siguen en los arb.
abstract final class GotaStrings {
  static const name = SkinText('Gota', 'Gota');
  static const tagline = SkinText('Tinta que sube con cada canción.', 'Ink that rises with every song.');

  // Navegación e Inicio
  static const home = SkinText('Inicio', 'Home');
  static const add = SkinText('Añadir', 'Add');
  static const pause = SkinText('Pausar', 'Pause');
  static const resume = SkinText('Seguir', 'Resume');
  static const nothingPlaying = SkinText('Elige algo que suene', 'Pick something to play');
  static const nothingPlayingBody = SkinText('Toca una playlist y la tinta sube.', 'Tap a playlist and the ink rises.');
  static const playlists = SkinText('Tus playlists', 'Your playlists');
  static const showAll = SkinText('Ver las {n}', 'Show all {n}');
  static const showLess = SkinText('Ver menos', 'Show less');
  static const inbox = SkinText('Bandeja', 'Inbox');
  static const empty = SkinText('Vacía', 'Empty');
  static const customize = SkinText('Personalizar', 'Customize');
  static const openPlayer = SkinText('Abrir reproductor', 'Open player');
  static const playlistOptions = SkinText('Opciones de {name}', 'Options for {name}');
  static const play = SkinText('Reproducir', 'Play');
  static const shufflePlay = SkinText('Reproducir en aleatorio', 'Shuffle play');
  static const close = SkinText('Cerrar', 'Close');
  static const back = SkinText('Volver', 'Back');
  static const more = SkinText('Más opciones', 'More options');

  // Bienvenida
  static const welcomeTitle = SkinText('Tu música cae aquí y aquí se queda', 'Your music lands here and stays here');
  static const welcomeBody = SkinText(
    'Elige una carpeta. Tus canciones se guardan en este dispositivo y suenan sin internet.',
    'Choose a folder. Your songs are kept on this device and play without internet.',
  );
  static const welcomeAction = SkinText('Elegir carpeta', 'Choose folder');

  // Reproductor
  static const previous = SkinText('Anterior', 'Previous');
  static const next = SkinText('Siguiente', 'Next');
  static const options = SkinText('Opciones', 'Options');
  static const dragHint = SkinText('Sube o baja la tinta para moverte por la canción',
      'Raise or lower the ink to move through the song');

  // Añadir
  static const addHint = SkinText('Canción, artista o enlace', 'Song, artist or link');
  static const discover = SkinText('Descubrir música', 'Discover music');
  static const discoverBody = SkinText('Mezclas, novedades y tus artistas', 'Mixes, new releases and your artists');
  static const downloading = SkinText('Descargando', 'Downloading');
  static const allLanded = SkinText('Nada pendiente. Lo que descargues cae aquí.', 'Nothing pending. Downloads land here.');

  // Bandeja
  static const rescan = SkinText('Buscar música nueva en la carpeta', 'Look for new music in the folder');
  static const inPlace = SkinText('Todo está en su sitio', 'Everything is in its place');

  // Estadísticas
  static const nothingPlayed = SkinText('No sonó nada', 'Nothing played');
  static const backToToday = SkinText('Volver a hoy', 'Back to today');
  static const mostPlayed = SkinText('Lo más escuchado', 'Most played');
  static const songs = SkinText('Canciones', 'Songs');
  static const artists = SkinText('Artistas', 'Artists');
  static const streakText = SkinText('días seguidos con música', 'days in a row with music');
  static const noMusic = SkinText('Sin música', 'No music');
  static const hourPicker = SkinText('Hora del día', 'Hour of the day');

  // Personalizar
  static const inkTitle = SkinText('Tinta', 'Ink');
  static const backgroundTitle = SkinText('Fondo', 'Background');
  static const inkNames = {
    'berenjena': SkinText('Berenjena', 'Aubergine'),
    'petroleo': SkinText('Petróleo', 'Teal'),
    'vino': SkinText('Vino', 'Wine'),
    'musgo': SkinText('Musgo', 'Moss'),
  };
  static const backgroundNames = {
    'papel': SkinText('Papel', 'Paper'),
    'mitad': SkinText('Mitad', 'Half'),
    'noche': SkinText('Noche', 'Night'),
  };
  static const showGota = SkinText('Mostrar a Gota', 'Show Gota');
  static const showCovers = SkinText('Carátulas en las playlists', 'Covers on playlists');
  static const showCoversBody =
      SkinText('En vez del dibujo, la carátula de su primera canción', 'The cover of the first song instead of the drawing');
  static const allSettings = SkinText('Todos los ajustes', 'All settings');

  // Dibujos de playlist
  static const changeIcon = SkinText('Cambiar dibujo', 'Change drawing');
  static const automatic = SkinText('Automático', 'Automatic');
  static const cover = SkinText('Carátula', 'Cover');
  static const picBus = SkinText('Bus', 'Bus');
  static const picPot = SkinText('Olla', 'Pot');
  static const picTimer = SkinText('Cronómetro', 'Stopwatch');
  static const picRadio = SkinText('Radio', 'Radio');
  static const picPencil = SkinText('Lápiz', 'Pencil');
  static const picMoon = SkinText('Luna', 'Moon');
  static const picSun = SkinText('Sol', 'Sun');
  static const picCup = SkinText('Taza', 'Cup');
  static const picUmbrella = SkinText('Paraguas', 'Umbrella');
  static const picLeaf = SkinText('Hoja', 'Leaf');
  static const picHeart = SkinText('Corazón', 'Heart');
  static const picFish = SkinText('Pez', 'Fish');
  static const picCassette = SkinText('Casete', 'Cassette');
  static const picBoat = SkinText('Barco', 'Boat');
  static const picCactus = SkinText('Cactus', 'Cactus');
  static const picBulb = SkinText('Bombilla', 'Light bulb');
  static const picCat = SkinText('Gato', 'Cat');
  static const picBolt = SkinText('Rayo', 'Lightning');

  // Escritorio
  static const nowPanel = SkinText('Mostrar u ocultar lo que suena', 'Show or hide now playing');

  static const windowMinimize = SkinText('Minimizar', 'Minimize');
  static const windowMaximize = SkinText('Maximizar', 'Maximize');
  static const windowRestore = SkinText('Restaurar', 'Restore');

  // Guía
  static const guideTitle = SkinText('Conoce a Gota', 'Meet Gota');
  static const guideDescription = SkinText('La tinta, el reproductor, los dibujos y tus gotas de música.',
      'The ink, the player, the drawings and your drops of music.');
  static const guideNow = SkinText(
    'Aquí está lo que suena. Gota cuelga despierta mientras hay música y se duerme cuando pausas.',
    'This is what is playing. Gota hangs awake while there is music and falls asleep when you pause.',
  );
  static const guideNowDesktop = SkinText(
    'Aquí está lo que suena. A la izquierda, Gota flota despierta mientras hay música y se duerme cuando pausas.',
    'This is what is playing. On the left, Gota floats awake while there is music and falls asleep when you pause.',
  );
  static const guideNavigation = SkinText(
    'Inicio, Añadir y Estadísticas. El círculo con la canción abre el reproductor y su aro marca por dónde va.',
    'Home, Add and Statistics. The circle with the song opens the player, and its ring shows how far along it is.',
  );
  static const guideNavigationDesktop = SkinText(
    'Todas las secciones están arriba. Debajo, la tinta sube con la canción: arrástrala para moverte.',
    'Every section is at the top. Below, the ink rises with the song: drag it to move around.',
  );
  static const guidePlaylists = SkinText(
    'Cada playlist tiene su dibujo. Mantén pulsada una para cambiarlo, usar su carátula, renombrarla o borrarla.',
    'Every playlist has its drawing. Press and hold one to change it, use its cover, rename it or delete it.',
  );
  static const guidePlaylistsDesktop = SkinText(
    'Cada playlist tiene su dibujo. Haz clic derecho para cambiarlo, usar su carátula, renombrarla o borrarla.',
    'Every playlist has its drawing. Right-click to change it, use its cover, rename it or delete it.',
  );
  static const guideShortcuts = SkinText(
    'La bandeja guarda lo que todavía no tiene playlist. Al lado están Explorar, tus listas inteligentes, el historial y tus amigos.',
    'The inbox holds what has no playlist yet. Next to it are Explore, your smart lists, your history and your friends.',
  );
  static const guideCustomize = SkinText(
    'Con esta gota eliges la tinta y el fondo, y decides si Gota se ve.',
    'This drop lets you choose the ink and the background, and whether Gota shows up.',
  );
  static const guideInk = SkinText(
    'La tinta sube mientras suena la canción. Arrastra a Gota hacia arriba o hacia abajo para adelantar o volver.',
    'The ink rises as the song plays. Drag Gota up or down to move forwards or back.',
  );
  static const guidePrecise = SkinText(
    'Para ir a un segundo exacto está la barra. Abajo, la letra, la cola y las opciones: temporizador, velocidad y ecualizador.',
    'For an exact second there is the bar. Around it, lyrics, queue and options: sleep timer, speed and equalizer.',
  );
  static const guideAdd = SkinText(
    'Escribe una canción o pega un enlace. Gota se llena de tinta con cada descarga.',
    'Type a song or paste a link. Gota fills with ink with every download.',
  );
  static const guideStats = SkinText(
    'Tu música por día, semana y mes. Cuanto más escuchas, más larga la gota; toca una para ver sus minutos.',
    'Your music by day, week and month. The more you listen, the longer the drop; tap one to see its minutes.',
  );
}
