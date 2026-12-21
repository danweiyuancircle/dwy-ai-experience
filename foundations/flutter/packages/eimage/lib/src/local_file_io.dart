import 'dart:io';

import 'package:foundations/flutter/painting.dart';

ImageProvider<Object> localImage(String path) => FileImage(File(path));
