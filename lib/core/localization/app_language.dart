import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings();

  static const _values = <String, String>{
    'dashboardTitle': 'Family Dashboard',
    'addChild': 'Add child',
    'editChild': 'Edit child',
    'settings': 'Family settings',
    'selectChild': 'Select learner',
    'noChildren': 'Add your first child profile to begin.',
    'studyPlan': 'Study routine',
    'studyPlannerTitle': 'Study planner',
    'planningStartsFromTakhti': 'Planning starts from Takhti {takhti}.',
    'plannerStudyDays': 'Study days',
    'plannerSessionTime': 'Session time',
    'edit': 'Edit',
    'plannerSessionLength': 'Session length',
    'plannerSessionMinutesSuffix': '{minutes} min',
    'reminderMinutesBeforeSuffix': '{minutes} min before',
    'saveRoutineGeneratePlan': 'Save routine and generate 3-month plan',
    'plannerNoGeneratedPlanYet':
        'No study plan has been generated yet. Save the routine to create scheduled lesson rows.',
    'statPlanned': 'Planned',
    'statScheduled': 'Scheduled',
    'statCompleted': 'Completed',
    'planStatusScheduled': 'Scheduled',
    'planStatusCompleted': 'Completed',
    'planStatusMissed': 'Missed',
    'planStatusRescheduled': 'Rescheduled',
    'planStatusSkipped': 'Skipped',
    'snackbarSelectStudyDay': 'Select at least one study day.',
    'planItemSubtitleTemplate': '{date} at {time} - {minutes} min',
    'takhtiWithNumber': 'Takhti {number}',
    'weekdayMon': 'Mon',
    'weekdayTue': 'Tue',
    'weekdayWed': 'Wed',
    'weekdayThu': 'Thu',
    'weekdayFri': 'Fri',
    'weekdaySat': 'Sat',
    'weekdaySun': 'Sun',
    'openStudyPlanner': 'Open study planner',
    'reminderBeforeSession': 'Reminder before session',
    'studyDays': 'Study days per week',
    'sessionDuration': 'Session duration',
    'repetitions': 'Repetitions per letter',
    'save': 'Save',
    'childName': 'Child name',
    'birthYear': 'Birth year',
    'approximateAge': 'Approximate age: {age} years',
    'removeChildFromDashboard': 'Remove from dashboard',
    'removeChildConfirmTitle': 'Remove learner?',
    'removeChildConfirmBody':
        'This hides the profile from your dashboard. Data tied to this learner stays in your account.',
    'removeChildConfirmAction': 'Remove',
    'plannerMarkCompleted': 'Mark completed',
    'plannerMarkMissed': 'Mark missed',
    'plannerMarkSkipped': 'Mark skipped',
    'plannerMarkScheduled': 'Mark scheduled',
    'plannerRescheduleLesson': 'Reschedule…',
    'learningPace': 'Learning pace',
    'takhti': 'Current Takhti',
    'mastery': 'Mastery threshold',
    'signedInAs': 'Signed in as',
    'signOut': 'Sign out',
    'cancel': 'Cancel',
    'replay': 'Replay',
  };

  TextDirection get textDirection => TextDirection.ltr;

  String text(String key) => _values[key] ?? key;
}
