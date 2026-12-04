// ⚠️ Deja la línea "package" que ya trae TU archivo (depende del nombre de tu proyecto).
package com.example.fitness_app

import io.flutter.embedding.android.FlutterFragmentActivity

// local_auth necesita una FragmentActivity para mostrar el diálogo biométrico.
// Con la FlutterActivity por defecto, authenticate() falla con "no_fragment_activity".
class MainActivity : FlutterFragmentActivity()