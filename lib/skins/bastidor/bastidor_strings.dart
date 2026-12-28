import '../skin_strings.dart';

abstract final class BastidorStrings {
  static const name = SkinText('Bastidor', 'Bastidor');
  static const tagline =
      SkinText('Un aparato modular que montas a tu gusto.', 'A modular device you arrange your way.');

  // Navegación.
  static const folders = SkinText('Carpetas', 'Folders');
  static const panel = SkinText('Panel', 'Panel');
  static const home = SkinText('Inicio', 'Home');
  static const add = SkinText('Añadir', 'Add');
  static const settings = SkinText('Ajustes', 'Settings');
  static const turnTo = SkinText('Girar el mando hasta {page}', 'Turn the knob to {page}');
  static const play = SkinText('Reproducir', 'Play');
  static const pause = SkinText('Pausar', 'Pause');
  static const next = SkinText('Siguiente', 'Next');
  static const previous = SkinText('Anterior', 'Previous');
  static const more = SkinText('Más', 'More');
  static const clear = SkinText('Borrar', 'Clear');
  static const search = SkinText('Buscar', 'Search');

  // Carpetas.
  static const notices = SkinText('Avisos', 'Alerts');
  static const friends = SkinText('Amigos', 'Friends');
  static const history = SkinText('Historial', 'History');
  static const smartLists = SkinText('Listas', 'Lists');
  static const listened = SkinText('Escucha', 'Stats');
  static const inboxWaiting = SkinText('Por ordenar', 'To sort');
  static const inboxClear = SkinText('Nada por ordenar', 'Nothing to sort');
  static const filter = SkinText('Mostrar', 'Show');
  static const songs = SkinText('{n} canciones', '{n} songs');
  static const oneSong = SkinText('1 canción', '1 song');
  static const noSongs = SkinText('Sin canciones', 'No songs');
  static const allMusic = SkinText('Toda tu música, por carpetas', 'All your music, in folders');

  // Bancos y montaje del panel.
  static const bankDiario = SkinText('Diario', 'Daily');
  static const bankLetra = SkinText('Letra', 'Lyrics');
  static const bankEstudio = SkinText('Estudio', 'Studio');
  static const bankCalma = SkinText('Calma', 'Calm');
  static const edit = SkinText('Montar', 'Arrange');
  static const editTip = SkinText('Mover, quitar o añadir módulos', 'Move, remove or add modules');
  static const editTitle = SkinText('Montar {bank}', 'Arrange {bank}');
  static const editHint = SkinText('Toca un módulo para moverlo o cambiar su tamaño.',
      'Tap a module to move it or change its size.');
  static const done = SkinText('Listo', 'Done');
  static const undo = SkinText('Deshacer', 'Undo');
  static const factory = SkinText('Volver al montaje de fábrica', 'Restore the factory layout');
  static const addModule = SkinText('Añadir módulo', 'Add module');
  static const swapModule = SkinText('Cambiar por otro', 'Swap for another');
  static const removeModule = SkinText('Quitar', 'Remove');
  static const width = SkinText('Ancho', 'Width');
  static const height = SkinText('Alto', 'Height');
  static const narrower = SkinText('Menos ancho', 'Narrower');
  static const wider = SkinText('Más ancho', 'Wider');
  static const shorter = SkinText('Menos alto', 'Shorter');
  static const taller = SkinText('Más alto', 'Taller');
  static const moveUp = SkinText('Subir', 'Move up');
  static const moveDown = SkinText('Bajar', 'Move down');
  static const moveLeft = SkinText('Mover a la izquierda', 'Move left');
  static const moveRight = SkinText('Mover a la derecha', 'Move right');
  static const resize = SkinText('Cambiar tamaño', 'Resize');
  static const emptyPanel = SkinText('Este panel está vacío', 'This panel is empty');
  static const emptyPanelBody =
      SkinText('Añade los módulos que uses y colócalos donde quieras.', 'Add the modules you use and place them anywhere.');
  static const allMounted = SkinText('Ya están todos montados.', 'They are all mounted already.');
  static const pickFolder = SkinText('Una de tus carpetas', 'One of your folders');
  static const blank = SkinText('Hueco libre: añadir módulo', 'Free slot: add module');

  // Módulos: nombre y para qué sirve.
  static const cover = SkinText('Carátula', 'Cover');
  static const coverBody = SkinText('La portada de lo que suena.', 'The artwork of what is playing.');
  static const title = SkinText('Título', 'Title');
  static const titleBody = SkinText('Canción, artista y añadir a una carpeta.', 'Song, artist and add to a folder.');
  static const transport = SkinText('Transporte', 'Transport');
  static const transportBody = SkinText('Anterior, reproducir y siguiente.', 'Previous, play and next.');
  static const wave = SkinText('Onda', 'Waveform');
  static const waveBody = SkinText('Avanza por la canción tocando su dibujo.', 'Move through the song on its waveform.');
  static const dial = SkinText('Dial', 'Dial');
  static const dialBody = SkinText('Gira para adelantar o volver con precisión.', 'Turn to seek with precision.');
  static const lyrics = SkinText('Letra', 'Lyrics');
  static const lyricsBody = SkinText('Sigue la letra línea a línea.', 'Follow the lyrics line by line.');
  static const queue = SkinText('Cola', 'Queue');
  static const queueBody = SkinText('Lo que viene; se puede reordenar.', 'What comes next; you can reorder it.');
  static const switches = SkinText('Interruptores', 'Switches');
  static const switchesBody = SkinText('Aleatorio, repetir, transiciones y más.', 'Shuffle, repeat, transitions and more.');
  static const eq = SkinText('Ecualizador', 'Equalizer');
  static const eqBody = SkinText('La curva, los ajustes y el interruptor.', 'The curve, presets and switch.');
  static const sleep = SkinText('Dormir', 'Sleep');
  static const sleepBody = SkinText('Pausa sola pasado un rato.', 'Pauses by itself after a while.');
  static const speed = SkinText('Velocidad', 'Speed');
  static const speedBody = SkinText('Más lento, más rápido y el tono.', 'Slower, faster and pitch.');
  static const volume = SkinText('Volumen', 'Volume');
  static const volumeBody = SkinText('El de Heardy, aparte del de Windows.', 'Heardy\'s own, apart from the system.');
  static const today = SkinText('Tiempo de hoy', 'Time today');
  static const todayBody = SkinText('Cuánto has escuchado hoy.', 'How long you listened today.');
  static const week = SkinText('Esta semana', 'This week');
  static const weekBody = SkinText('Una barra por día.', 'One bar per day.');
  static const mixer = SkinText('Mezclador', 'Mixer');
  static const mixerBody = SkinText('Heardy Mixer y tus mixes.', 'Heardy Mixer and your mixes.');
  static const mixes = SkinText('Mis mixes', 'My mixes');
  static const link = SkinText('Añadir música', 'Add music');
  static const linkBody = SkinText('Pegar un enlace o explorar.', 'Paste a link or explore.');
  static const paste = SkinText('Pegar enlace', 'Paste link');
  static const inbox = SkinText('Bandeja', 'Inbox');
  static const inboxBody = SkinText('Canciones que aún no están en una carpeta.', 'Songs that are not in a folder yet.');
  static const folder = SkinText('Carpeta', 'Folder');
  static const folderGone = SkinText('Esta carpeta ya no existe', 'This folder no longer exists');
  static const off = SkinText('Apagado', 'Off');
  static const shuffle = SkinText('Aleatorio', 'Shuffle');
  static const repeat = SkinText('Repetir', 'Repeat');
  static const repeatOne = SkinText('Una', 'One');
  static const transition = SkinText('Transición', 'Transition');
  static const back10 = SkinText('Volver 10 segundos', 'Back 10 seconds');
  static const forward10 = SkinText('Adelantar 10 segundos', 'Forward 10 seconds');
  static const lyricsWait = SkinText('Buscando la letra…', 'Looking for the lyrics…');
  static const lyricsFull = SkinText('Ver la letra completa', 'See the full lyrics');
  static const translate = SkinText('Traducir la letra', 'Translate the lyrics');
  static const nothingPlaying = SkinText('Nada sonando', 'Nothing playing');
  static const nothingPlayingBody =
      SkinText('Elige una carpeta y pulsa reproducir.', 'Choose a folder and press play.');
  static const openFolders = SkinText('Ver mis carpetas', 'See my folders');
  static const presetNext = SkinText('Ajuste siguiente', 'Next preset');
  static const presetPrevious = SkinText('Ajuste anterior', 'Previous preset');

  // Playlist.
  static const follow = SkinText('Reproducir', 'Play');
  static const junction = SkinText('Mezcla', 'Blend');
  static const junctionSeconds = SkinText('Mezcla de {s} s', '{s} s blend');
  static const junctionPending = SkinText('Sin preparar', 'Not prepared');
  static const junctionOff = SkinText('Corte normal', 'Plain cut');

  // Añadir y explorar.
  static const addSubtitle = SkinText('De un enlace o explorando', 'From a link or exploring');
  static const tuner = SkinText('Explorar música', 'Explore music');
  static const tunerBody =
      SkinText('Tendencias, novedades y recomendaciones, por emisoras.', 'Charts, releases and picks, as stations.');
  static const stationPrevious = SkinText('Emisora anterior', 'Previous station');
  static const stationNext = SkinText('Emisora siguiente', 'Next station');
  static const inputTitle = SkinText('Pega un enlace', 'Paste a link');
  static const analyze = SkinText('Buscar', 'Look up');
  static const importFile = SkinText('Importar', 'Import');
  static const rescan = SkinText('Buscar nuevas', 'Look for new');
  static const top = SkinText('Lo más escuchado', 'Most played');
  static const topSongs = SkinText('Canciones', 'Songs');
  static const topArtists = SkinText('Artistas', 'Artists');
  static const kind = SkinText('Qué buscar', 'What to find');
  static const minimize = SkinText('Minimizar', 'Minimise');
  static const maximize = SkinText('Maximizar', 'Maximise');
  static const restore = SkinText('Restaurar', 'Restore');
  static const close = SkinText('Cerrar', 'Close');
  static const stationEmpty = SkinText('Esta emisora está vacía por ahora', 'This station is empty for now');
  static const downloads = SkinText('Descargas', 'Downloads');

  // Estadísticas.
  static const stats = SkinText('Escucha', 'Listening');
  static const clockTitle = SkinText('A qué hora escuchas', 'When you listen');
  static const clockPeak = SkinText('Tu hora fuerte: {hour}', 'Your peak hour: {hour}');
  static const byBar = SkinText('Toca una barra para ver su tiempo', 'Tap a bar to see its time');
  static const nowPage = SkinText('Letra y cola', 'Lyrics and queue');

  // Opciones.
  static const presets = SkinText('Montajes completos', 'Complete setups');
  static const presetsBody = SkinText('Cambian el material, las teclas y el panel de una vez.',
      'They change the material, keys and panel at once.');
  static const material = SkinText('Material', 'Material');
  static const enamel = SkinText('Esmalte verde', 'Green enamel');
  static const graphite = SkinText('Grafito', 'Graphite');
  static const rust = SkinText('Óxido', 'Rust');
  static const cobalt = SkinText('Cobalto', 'Cobalt');
  static const chalk = SkinText('Tiza', 'Chalk');
  static const keys = SkinText('Teclas', 'Keys');
  static const keysSolid = SkinText('Relieve', 'Raised');
  static const keysFlat = SkinText('Planas', 'Flat');
  static const keysRound = SkinText('Redondas', 'Round');
  static const joints = SkinText('Módulos', 'Modules');
  static const apart = SkinText('Separados', 'Apart');
  static const joined = SkinText('Unidos', 'Joined');
  static const density = SkinText('Tamaño', 'Size');
  static const compact = SkinText('Compacto', 'Compact');
  static const normal = SkinText('Normal', 'Normal');
  static const wide = SkinText('Amplio', 'Large');
  static const labels = SkinText('Rótulos', 'Labels');
  static const labelsAll = SkinText('Todos', 'All');
  static const labelsFew = SkinText('Mínimos', 'Few');
  static const selector = SkinText('Selector', 'Selector');
  static const rotary = SkinText('Giratorio', 'Rotary');
  static const slider = SkinText('Corredera', 'Slider');
  static const shelf = SkinText('Carpetas', 'Folders');
  static const plates = SkinText('Placas', 'Plates');
  static const list = SkinText('Lista', 'List');
  static const arrangeNow = SkinText('Montar mi panel', 'Arrange my panel');

  // Guía.
  static const guideTitle = SkinText('Conoce Bastidor', 'Meet Bastidor');
  static const guideBody =
      SkinText('El mando, las carpetas y cómo montar tu panel.', 'The knob, the folders and how to build your panel.');
  static const guideKnob = SkinText(
      'Gira el mando o toca un rótulo para cambiar de pantalla. En las opciones del tema puedes cambiarlo por una corredera.',
      'Turn the knob or tap a label to change screens. You can swap it for a slider in the theme options.');
  static const guideRail = SkinText('Desde aquí llegas a todo: tus carpetas, añadir música, explorar y los ajustes.',
      'Everything starts here: your folders, adding music, exploring and settings.');
  static const guideFolders = SkinText(
      'Cada carpeta enseña sus canciones de canto: cuanto más ancho el lomo, más dura la canción.',
      'Each folder shows its songs edge-on: the wider the spine, the longer the song.');
  static const guideShortcuts = SkinText('Avisos, amigos, historial, listas automáticas y cuánto escuchas.',
      'Alerts, friends, history, automatic lists and how much you listen.');
  static const guideBanks = SkinText('Tienes cuatro paneles guardados, del 1 al 4. Cambia de uno a otro cuando quieras; con teclado, pulsa su número.',
      'You have four saved panels, 1 to 4. Switch between them any time; on a keyboard, press the number.');
  static const guidePanel = SkinText('Este es tu panel. Todo lo que ves son módulos: puedes quitarlos, moverlos o cambiarlos de tamaño.',
      'This is your panel. Everything here is a module you can remove, move or resize.');
  static const guideEdit = SkinText(
      'La herramienta abre el montaje: toca un módulo para arrastrarlo, estirarlo por la esquina, cambiarlo por otro o quitarlo. Las flechas del teclado también lo mueven.',
      'The tool opens arranging: tap a module to drag it, stretch it from the corner, swap it for another or remove it. The arrow keys move it too.');
  static const guideOptions = SkinText('En Ajustes, Temas, eliges el material, la forma de las teclas y el tamaño.',
      'In Settings, Themes, you choose the material, the key style and the size.');
}
