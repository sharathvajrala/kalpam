package com.kalpamapp.kalpam

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity (a FlutterActivity) shares its engine with the
// background media service, so pooja audio keeps running when locked.
class MainActivity : AudioServiceActivity()
