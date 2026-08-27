/// 완료 화면에 띄울 격려 문구. 순수 함수라 위젯 없이 테스트할 수 있다.
///
/// [streak] 연속 운동 일수, [todayCount] 오늘 완료한 세션 수.
String streakMessage(int streak, int todayCount) {
  if (todayCount >= 2) return '오늘 $todayCount번째 운동 💪';
  if (streak >= 2) return '🔥 $streak일 연속!';
  if (streak == 1) return '연속 기록 시작! 내일도 만나요';
  return '오늘도 멋지게 해냈어요 💪';
}
