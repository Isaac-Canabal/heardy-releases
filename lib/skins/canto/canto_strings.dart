import '../skin_strings.dart';

/// Textos propios de Canto. Los compartidos siguen en los arb.
abstract final class CantoStrings {
  static const name = SkinText('Canto', 'Canto');
  static const tagline = SkinText('Tu música como lomos en una estantería.', 'Your music as spines on a shelf.');

  // Navegación
  static const shelf = SkinText('Estante', 'Shelf');
  static const bring = SkinText('Traer', 'Bring');
  static const more = SkinText('Todo lo demás', 'Everything else');
  static const nothingPlaying = SkinText('Nada en la mano', 'Nothing in hand');
  static const nothingPlayingHint = SkinText('Saca un lomo y tócalo', 'Pull out a spine and tap it');
  static const goToShelf = SkinText('Ir a un estante', 'Go to a shelf');
  static const play = SkinText('Reproducir', 'Play');
  static const pause = SkinText('Pausar', 'Pause');
  static const previous = SkinText('Anterior', 'Previous');
  static const next = SkinText('Siguiente', 'Next');
  static const options = SkinText('Opciones', 'Options');
  static const close = SkinText('Cerrar', 'Close');
  static const open = SkinText('Abrir', 'Open');

  // Estante
  static const listenedToday = SkinText('escuchados hoy', 'listened today');
  static const nothingToday = SkinText('Hoy no ha sonado nada', 'Nothing played today');
  static const looseSongs = SkinText('{n} sin colocar', '{n} not shelved');
  static const looseBody = SkinText('Canciones que aún no tienen playlist', 'Songs that have no playlist yet');
  static const sortOut = SkinText('Repartir', 'Sort out');
  static const emptyShelf = SkinText('Estante vacío', 'Empty shelf');
  static const songs = SkinText('{n} canciones', '{n} songs');
  static const oneSong = SkinText('1 canción', '1 song');
  static const moreSongs = SkinText('{n} más', '{n} more');
  static const pullOut = SkinText('sacar la funda', 'pull out the sleeve');
  static const jumpAlong = SkinText('Recorrer el estante', 'Move along the shelf');
  static const back = SkinText('Atrás en el estante', 'Back along the shelf');
  static const forward = SkinText('Adelante en el estante', 'Forward along the shelf');

  // Playlist
  static const flip = SkinText('Hojear', 'Flip through');
  static const list = SkinText('Lista', 'List');
  static const searchHere = SkinText('Buscar aquí', 'Search here');
  static const shuffle = SkinText('Barajar', 'Shuffle');
  static const mixTwo = SkinText('Mezclar dos canciones', 'Mix two songs');
  static const bringHere = SkinText('Traer música aquí', 'Bring music here');
  static const songOptions = SkinText('Opciones de la canción', 'Song options');
  static const transitions = SkinText('Transiciones entre canciones', 'Transitions between songs');
  static const playNext = SkinText('Que suene después', 'Play next');
  static const ruler = SkinText('Canción {n} de {total}', 'Song {n} of {total}');

  // En la mano
  static const cover = SkinText('Portada', 'Sleeve');
  static const lyrics = SkinText('Letra', 'Lyrics');
  static const queue = SkinText('Cola', 'Queue');
  static const translate = SkinText('Traducir', 'Translate');
  static const playerOptions = SkinText('Barajar, repetir, velocidad, ecualizador…', 'Shuffle, repeat, speed, equalizer…');
  static const seeArtist = SkinText('Ver artista', 'View artist');
  static const goToPlaylist = SkinText('Ir a su estante', 'Go to its shelf');

  // Traer
  static const rescan = SkinText('Buscar canciones nuevas en la carpeta', 'Look for new songs in the folder');
  static const gaps = SkinText('Huecos en tus estantes', 'Gaps on your shelves');
  static const gapsHint = SkinText('Cabría entre dos canciones que ya tienes.', 'It would fit between two songs you already have.');
  static const readLink = SkinText('Leer el enlace', 'Read the link');
  static const listen = SkinText('Escuchar', 'Listen');
  static const explore = SkinText('Explorar', 'Explore');
  static const bringFiles = SkinText('Traer archivos de este dispositivo', 'Bring files from this device');
  static const nextGap = SkinText('Otro hueco', 'Another gap');

  // Estadísticas
  static const statistics = SkinText('Estadísticas', 'Statistics');
  static const day = SkinText('Día', 'Day');
  static const week = SkinText('Semana', 'Week');
  static const month = SkinText('Mes', 'Month');
  static const hours = SkinText('A qué horas escuchas', 'When you listen');
  static const byTime = SkinText('Lo que más sonó', 'Most played');
  static const topSongs = SkinText('Canciones', 'Songs');
  static const topArtists = SkinText('Artistas', 'Artists');
  static const nothingHere = SkinText('Nada en este estante', 'Nothing on this shelf');
  static const nothingHereBody = SkinText('Lo que escuches se irá colocando aquí.', 'What you listen to will line up here.');
  static const streak = SkinText('días seguidos', 'days in a row');
  static const dailyAverage = SkinText('de media al día', 'a day on average');
  static const playsLabel = SkinText('reproducciones', 'plays');
  static const songsHeard = SkinText('canciones distintas', 'different songs');

  // Opciones
  static const moreOptions = SkinText('Más ajustes de los lomos', 'More spine settings');
  static const presetTitle = SkinText('Cómo está tu estantería', 'How your shelves look');
  static const wallTitle = SkinText('Color de la pared', 'Wall colour');
  static const detailTitle = SkinText('Cuánto se ve en el estante', 'How much the shelf shows');
  static const storageTitle = SkinText('Discos en el estante', 'Records on the shelf');
  static const insideTitle = SkinText('Dentro de una playlist', 'Inside a playlist');
  static const handTitle = SkinText('Al sonar', 'While playing');
  static const letterTitle = SkinText('Letra de los lomos', 'Spine lettering');
  static const widthTitle = SkinText('El grosor del lomo es', 'Spine thickness is');
  static const heightTitle = SkinText('La altura del lomo es', 'Spine height is');
  static const colorTitle = SkinText('Color de los lomos', 'Spine colour');
  static const orderTitle = SkinText('Orden en el estante', 'Order on the shelf');
  static const densityTitle = SkinText('Tamaño', 'Size');
  static const readingTitle = SkinText('Los títulos se leen', 'Titles read');
  static const fineTuning = SkinText('Ajuste fino de los lomos', 'Fine-tune the spines');

  static const presets = [
    SkinText('Calma', 'Calm'),
    SkinText('Penumbra', 'Dusk'),
    SkinText('Tienda', 'Record shop'),
    SkinText('Archivo', 'Archive'),
    SkinText('Sótano', 'Basement'),
    SkinText('Verbena', 'Street party'),
  ];
  static const walls = [
    SkinText('Bruma', 'Mist'),
    SkinText('Cielo', 'Sky'),
    SkinText('Chicle', 'Bubblegum'),
    SkinText('Pistacho', 'Pistachio'),
    SkinText('Cal', 'Lime wash'),
    SkinText('Taxi', 'Taxi'),
    SkinText('Botella', 'Bottle'),
    SkinText('Noche', 'Night'),
  ];
  static const details = [SkinText('Lo justo', 'Just enough'), SkinText('Todo', 'Everything')];
  static const storages = [SkinText('De canto', 'Spine out'), SkinText('En pilas', 'In piles'), SkinText('De frente', 'Face out')];
  static const insides = [flip, list];
  static const hands = [SkinText('La funda', 'The sleeve'), SkinText('La letra', 'The lyrics')];
  static const letters = [
    SkinText('Grotesca', 'Grotesque'),
    SkinText('Ancha', 'Wide'),
    SkinText('Clarendon', 'Clarendon'),
    SkinText('Mono', 'Mono'),
  ];
  static const widths = [SkinText('Lo que dura', 'Its length'), SkinText('Lo que suena', 'Its plays'), SkinText('Igual', 'The same')];
  static const heights = [SkinText('Igual', 'The same'), SkinText('Lo que dura', 'Its length'), SkinText('Lo que suena', 'Its plays')];
  static const colors = [
    SkinText('Suave', 'Soft'),
    SkinText('De su funda', 'From its sleeve'),
    SkinText('Por estante', 'By shelf'),
    SkinText('Por escuchas', 'By plays'),
  ];
  static const orders = [
    SkinText('A mano', 'By hand'),
    SkinText('Por artista', 'By artist'),
    SkinText('Por título', 'By title'),
    SkinText('Por duración', 'By length'),
  ];
  static const densities = [SkinText('Aire', 'Airy'), SkinText('Amplio', 'Roomy'), SkinText('Medio', 'Medium'), SkinText('Apretado', 'Tight')];
  static const readings = [SkinText('Hacia abajo', 'Downwards'), SkinText('Hacia arriba', 'Upwards')];

  // Guía
  static const guideTitle = SkinText('Conoce Canto', 'Get to know Canto');
  static const guideDescription = SkinText(
    'Tu estantería: lomos, fundas y huecos.',
    'Your shelves: spines, sleeves and gaps.',
  );
  static const guideShelf = SkinText(
    'Cada playlist es un estante y cada canción, un lomo. Cuanto más ancho el lomo, más dura la canción. Desliza el estante para recorrerlo.',
    'Each playlist is a shelf and each song a spine. The wider the spine, the longer the song. Swipe the shelf to move along it.',
  );
  static const guidePull = SkinText(
    'Toca un lomo y sale su funda. Toca la funda para que suene, o el lomo otra vez para guardarla.',
    'Tap a spine and its sleeve slides out. Tap the sleeve to play it, or the spine again to put it back.',
  );
  static const guideToday = SkinText(
    'Lo que has escuchado hoy. Al tocarlo ves tus días, semanas y meses, también en lomos.',
    'What you have listened to today. Tap it for your days, weeks and months, also as spines.',
  );
  static const guideMore = SkinText(
    'Aquí está todo lo demás: ir a un estante, crear playlists, Explorar, Bandeja, historial, amigos y Ajustes.',
    'Everything else is here: go to a shelf, create playlists, Explore, Inbox, history, friends and Settings.',
  );
  static const guideNav = SkinText(
    'Estante es tu biblioteca y Traer añade música. En medio, lo que suena: tócalo para tenerlo en la mano.',
    'Shelf is your library and Bring adds music. In between is what is playing: tap it to hold it in your hand.',
  );
  static const guideNavDesktop = SkinText(
    'Las secciones y tus estantes, siempre a mano. Toca una playlist para abrirla.',
    'The sections and your shelves, always at hand. Click a playlist to open it.',
  );
  static const guidePlaylist = SkinText(
    'Dentro de una playlist se hojean las fundas una a una: desliza la de delante, o arrastra la regla de abajo para saltar. «Lista» las muestra todas con su título.',
    'Inside a playlist you flip through the sleeves one by one: swipe the front one, or drag the ruler below to jump. “List” shows them all with their titles.',
  );
  static const guideHand = SkinText(
    'La canción que tienes en la mano. Toca la funda, o «Letra», para darle la vuelta y leer la letra por detrás.',
    'The song in your hand. Tap the sleeve, or “Lyrics”, to flip it and read the lyrics on the back.',
  );
  static const guideGaps = SkinText(
    'Pega un enlace para traer música. Más abajo, sugerencias puestas entre dos canciones tuyas, en el hueco donde encajarían.',
    'Paste a link to bring music. Below it, suggestions placed between two of your songs, in the gap where they would fit.',
  );
  static const guideStats = SkinText(
    'Tu tiempo, de día, semana o mes. Toca un lomo para ver cuánto escuchaste.',
    'Your time by day, week or month. Tap a spine to see how long you listened.',
  );
  static const guideThemes = SkinText(
    'Aquí cambias la pared, la letra y cómo se guardan los discos: de canto, en pilas o de frente.',
    'Change the wall, the lettering and how records are kept here: spine out, in piles or face out.',
  );
}
