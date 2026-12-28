import '../skin_strings.dart';

/// Textos propios del tema, en los dos idiomas.
abstract final class SumiStrings {
  static const name = SkinText('Sumi', 'Sumi');
  static const tagline = SkinText('Papel de arroz, grabados y calma.', 'Rice paper, prints and calm.');

  static const navHome = SkinText('Inicio', 'Home');
  static const navPlaying = SkinText('Suena', 'Playing');
  static const navTime = SkinText('Tu tiempo', 'Your time');
  static const yourLists = SkinText('Tus listas', 'Your playlists');
  static const morning = SkinText('Buenos días', 'Good morning');
  static const afternoon = SkinText('Buenas tardes', 'Good afternoon');
  static const night = SkinText('Buenas noches', 'Good evening');

  static const play = SkinText('Reproducir', 'Play');
  static const pause = SkinText('Pausar', 'Pause');
  static const next = SkinText('Siguiente', 'Next');
  static const previous = SkinText('Anterior', 'Previous');
  static const back10 = SkinText('Atrás 10 segundos', 'Back 10 seconds');
  static const forward10 = SkinText('Adelante 10 segundos', 'Forward 10 seconds');
  static const positionOf = SkinText('{a} de {b}', '{a} of {b}');
  static const openPlayer = SkinText('Abrir el reproductor', 'Open the player');
  static const closePanel = SkinText('Cerrar el panel', 'Close the panel');
  static const playerOptions = SkinText('Opciones de reproducción', 'Playback options');
  static const miniWindow = SkinText('Ventana pequeña', 'Small window');
  static const nothingTitle = SkinText('Aún no suena nada', 'Nothing is playing yet');
  static const nothingBody = SkinText('Abre una lista y elige una canción.', 'Open a playlist and pick a song.');
  static const seeLists = SkinText('Ver tus listas', 'See your playlists');
  static const moreFor = SkinText('Más acciones para {name}', 'More actions for {name}');

  static const index = SkinText('Índice', 'Index');
  static const search = SkinText('Buscar', 'Search');
  static const settings = SkinText('Ajustes', 'Settings');
  static const smartLists = SkinText('Listas inteligentes', 'Smart playlists');
  static const friends = SkinText('Amigos', 'Friends');
  static const history = SkinText('Historial', 'History');
  static const notices = SkinText('Avisos', 'Notifications');
  static const mixes = SkinText('Mezclas', 'Mixes');
  static const pending = SkinText('{n} por ver', '{n} to see');
  static const findList = SkinText('Buscar una lista', 'Find a playlist');
  static const openList = SkinText('Abrir la lista {name}', 'Open the playlist {name}');
  static const playList = SkinText('Reproducir {name}', 'Play {name}');
  static const songs = SkinText('{n} canciones', '{n} songs');
  static const oneSong = SkinText('1 canción', '1 song');
  static const inCloud = SkinText('en línea', 'online');

  static const changePrint = SkinText('Cambiar la lámina', 'Change the print');
  static const printTitle = SkinText('Lámina', 'Print');
  static const colour = SkinText('Color', 'Colour');
  static const originalPrint = SkinText('Volver a su lámina', 'Back to its own print');
  static const listOptions = SkinText('Opciones de la lista', 'Playlist options');
  static const sort = SkinText('Ordenar', 'Sort');

  static const motifs = {
    'velada': SkinText('Gramófono', 'Gramophone'),
    'aguacero': SkinText('Audífonos', 'Headphones'),
    'sierra': SkinText('Disco y sierra', 'Record and hills'),
    'tambora': SkinText('Tambor', 'Drum'),
    'madera': SkinText('Guitarra', 'Guitar'),
    'sobremesa': SkinText('Casete', 'Cassette'),
    'radio': SkinText('Radio', 'Radio'),
    'acordeon': SkinText('Acordeón', 'Accordion'),
    'trompeta': SkinText('Trompeta', 'Trumpet'),
    'piano': SkinText('Piano', 'Piano'),
    'microfono': SkinText('Micrófono', 'Microphone'),
    'marimba': SkinText('Marimba', 'Marimba'),
    'caja': SkinText('Caja de discos', 'Record crate'),
  };
  static const earths = {
    'ocre': SkinText('Ocre', 'Ochre'),
    'indigo': SkinText('Índigo', 'Indigo'),
    'musgo': SkinText('Musgo', 'Moss'),
    'caqui': SkinText('Caqui', 'Persimmon'),
    'barro': SkinText('Barro', 'Clay'),
    'arena': SkinText('Arena', 'Sand'),
  };

  static const bring = SkinText('Trae una\ncanción', 'Bring in\na song');
  static const linkHint = SkinText('Pega un enlace', 'Paste a link');
  static const paste = SkinText('Pegar', 'Paste');
  static const findByName = SkinText('Buscar por nombre', 'Search by name');
  static const fromDevice = SkinText('Desde este aparato', 'From this device');
  static const onTheWay = SkinText('En camino', 'On the way');
  static const notArrived = SkinText('No llegaron', 'Did not arrive');
  static const waiting = SkinText('En espera', 'Waiting');
  static const stopAll = SkinText('Parar todo', 'Stop all');
  static const stop = SkinText('Parar', 'Stop');
  static const clear = SkinText('Limpiar', 'Clear');
  static const remove = SkinText('Quitar', 'Remove');
  static const later = SkinText('Para más tarde', 'For later');
  static const retry = SkinText('Reintentar', 'Try again');
  static const inboxNote = SkinText('Archivos que ya tienes en el dispositivo', 'Files you already have on this device');
  static const andMore = SkinText('Y {n} más.', 'And {n} more.');

  static const songsTab = SkinText('Canciones', 'Songs');
  static const artistsTab = SkinText('Artistas', 'Artists');
  static const nothingHeard = SkinText('Aquí no sonó nada', 'Nothing played here');
  static const backToday = SkinText('Volver a hoy', 'Back to today');
  static const backWeek = SkinText('Volver a esta semana', 'Back to this week');
  static const backMonth = SkinText('Volver a este mes', 'Back to this month');
  static const hoursTitle = SkinText('A qué horas escuchas', 'When you listen');
  static const noon = SkinText('Mediodía', 'Noon');
  static const midnight = SkinText('Medianoche', 'Midnight');
  static const notYet = SkinText('aún no llega', 'not here yet');
  static const streak = SkinText('de racha', 'streak');
  static const favourite = SkinText('hora favorita', 'favourite hour');
  static const barsLabel = SkinText('Gráfica de escucha', 'Listening chart');
  static const dialLabel = SkinText('Tiempo por hora del día', 'Time by hour of the day');

  static const minimize = SkinText('Minimizar', 'Minimise');
  static const maximize = SkinText('Maximizar', 'Maximise');
  static const restore = SkinText('Restaurar', 'Restore');

  static const paper = SkinText('Papel', 'Paper');
  static const papers = {
    'arroz': SkinText('Arroz', 'Rice'),
    'kraft': SkinText('Kraft', 'Kraft'),
    'cal': SkinText('Cal', 'Lime'),
    'noche': SkinText('Noche', 'Night'),
  };
  static const season = SkinText('Estación', 'Season');
  static const seasons = {
    'primavera': SkinText('Primavera', 'Spring'),
    'verano': SkinText('Verano', 'Summer'),
    'otono': SkinText('Otoño', 'Autumn'),
    'invierno': SkinText('Invierno', 'Winter'),
  };
  static const vertical = SkinText('Títulos verticales', 'Vertical titles');
  static const verticalNote = SkinText('Solo en listas de nombre corto.', 'Only for playlists with short names.');
  static const covers = SkinText('Carátulas en las canciones', 'Covers next to songs');
  static const playerShows = SkinText('El reproductor enseña', 'The player shows');
  static const print = SkinText('Lámina', 'Print');
  static const cover = SkinText('Portada', 'Cover');

  static const guideTitle = SkinText('Guía de Sumi', 'Sumi guide');
  static const guideDescription = SkinText('Las láminas, el sol y dónde quedó cada cosa.', 'The prints, the sun and where everything is.');
  static const guideNav = SkinText(
    'Cuatro sitios: Inicio, lo que Suena, Añadir y Tu tiempo.',
    'Four places: Home, what is Playing, Add and Your time.',
  );
  static const guideNavDesktop = SkinText(
    'En el lomo de tinta están todas las secciones, con Ajustes abajo del todo.',
    'The ink spine holds every section, with Settings at the very bottom.',
  );
  static const guideHero = SkinText(
    'Cada lista tiene su propia lámina. Aquí ves la de la lista que suena; tócala para abrirla.',
    'Every playlist has its own print. This one belongs to the playlist you are hearing; tap it to open it.',
  );
  static const guideLists = SkinText(
    'Tus listas. Mantén pulsada una para cambiarle la lámina y el color, renombrarla o eliminarla.',
    'Your playlists. Press and hold one to change its print and colour, rename it or delete it.',
  );
  static const guideIndex = SkinText(
    'El índice guarda lo demás: Explorar, Bandeja, listas inteligentes, mezclas, amigos, avisos e historial.',
    'The index keeps the rest: Explore, Inbox, smart playlists, mixes, friends, notifications and history.',
  );
  static const guideSun = SkinText(
    'El sol cruza la lámina mientras avanza la canción: sale al empezar y se pone al terminar. Arrástralo para adelantar o volver.',
    'The sun crosses the print as the song goes on: it rises at the start and sets at the end. Drag it to move forward or back.',
  );
  static const guideActions = SkinText(
    'Letra, cola y opciones. En las opciones están el temporizador, la velocidad y el ecualizador.',
    'Lyrics, queue and options. The options hold the sleep timer, the speed and the equaliser.',
  );
  static const guideStats = SkinText(
    'Tu tiempo por día, semana o mes. Toca una barra, un día o un rayo del sol para leerlo.',
    'Your time by day, week or month. Tap a bar, a day or a sunray to read it.',
  );
  static const guideDial = SkinText(
    'Un reloj de sol: arriba el mediodía, abajo la medianoche. Los rayos largos son las horas en que más escuchas.',
    'A sundial: noon at the top, midnight at the bottom. The long rays are the hours you listen most.',
  );
  static const guideLook = SkinText(
    'En Ajustes > Temas eliges el papel, la estación y si quieres ver carátulas.',
    'In Settings > Themes you choose the paper, the season and whether to see covers.',
  );
}
