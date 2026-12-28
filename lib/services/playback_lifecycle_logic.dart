import 'package:audio_service/audio_service.dart' show AudioProcessingState;
import 'package:just_audio/just_audio.dart' show ProcessingState;

/// Estado que se publica al sistema. just_audio emite `idle` cada vez que se
/// carga una fuente y audio_service lo toma como "parar": da de baja el
/// servicio en primer plano y, si la reproducción no llegó a detenerse, nunca
/// lo vuelve a levantar. Mientras hay una carga en curso eso es `loading`; una
/// parada real o una carga fallida sí se publican como `idle`.
AudioProcessingState publishedProcessingState(ProcessingState state, {required bool loadingSource}) =>
    switch (state) {
      ProcessingState.idle => loadingSource ? AudioProcessingState.loading : AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };

/// Si al reabrir la app la música sigue sola. En Android, que el estado
/// guardado diga "sonando" significa que el sistema mató el proceso: arrancar
/// audio por sorpresa molesta más que un toque en reproducir.
bool resumesPlaybackOnRestore({required bool wasPlaying, required bool isAndroid}) => wasPlaying && !isAndroid;
