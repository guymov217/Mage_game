extends RefCounted
## Geometry shared by gameplay bodies and the camera's cover queries.
## Offline effect renderers also load these flags, without game autoloads.
const WORLD := 1
const RUBBLE := 32
const COVER := WORLD | RUBBLE
