import 'dart:math' as math;

import '../../../core/domain/user_facing_exception.dart';

import 'package:flutter/material.dart';

import '../../../core/activity/activity_tracking_scope.dart';
import '../../../core/domain/app_platform.dart';

import '../../../core/bloc/bloc_future_builder.dart';
import '../../../core/theme/tradex_colors.dart';
import '../../../core/theme/tradex_design_system.dart';
import '../domain/repositories/learn_repository.dart';
import 'course_video_player_screen.dart';
import 'learn_dashboard_widgets.dart';
import '../../catalog/presentation/secure_workflow_screens.dart';

part 'screens/learn_home_screen.dart';
part 'screens/learn_subject_screens.dart';
part 'screens/lesson_viewer_screen.dart';
part 'screens/my_learning_screen.dart';
part 'screens/ask_tradex_ai_screen.dart';
part 'screens/premium_access_screen.dart';
part 'screens/learn_progress_settings_screens.dart';
part 'screens/assignment_screens.dart';
part 'widgets/learn_shared_widgets.dart';
part 'widgets/learn_curriculum_widgets.dart';

const _gold = TradeXColors.goldBright;
