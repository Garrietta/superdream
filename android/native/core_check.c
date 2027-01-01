// Runs a cartridge without a screen: boots, plays, saves, restores and compares.
#include "GameCore.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static unsigned long hash(void) { unsigned long h = 5381; const uint32_t *v = gameVideo(); for (int i = 0; i < gameWidth() * gameHeight(); i++) h = h * 33 ^ v[i]; return h; }
int main(int argc, char **argv) {
  if (argc < 3 || !gameRecognizes(argv[1])) return puts("not a cartridge"), 1;
  int size = gameBoot(argv[1], argv[2]); if (!size) return puts("did not boot"), 1;
  float l[800], r[800]; double loud = 0;
  for (int i = 0; i < 300; i++) { gameStep(i % 60 < 4 ? 8 : 0); gameAudio(l, r, 800); for (int k = 0; k < 800; k++) loud += l[k] * l[k]; }
  void *state = malloc(size); if (!gameSave(state)) return puts("no state"), 1;
  for (int i = 0; i < 60; i++) gameStep(16); unsigned long a = hash();
  if (!gameRestore(state, size)) return puts("no restore"), 1;
  for (int i = 0; i < 60; i++) gameStep(16); unsigned long b = hash();
  printf("%dx%d at %.4f Hz, state %d bytes, sound energy %.2f, replay %s\n", gameWidth(), gameHeight(), gameRate(), size, loud, a == b ? "matches" : "DIFFERS");
  gameClose(); return a != b;
}
