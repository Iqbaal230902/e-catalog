import '../../../shared/ui.dart';

/// Server sudah tidak menerima versi aplikasi ini.
class UpdateScreen extends StatelessWidget {
  const UpdateScreen({super.key});

  @override
  Widget build(BuildContext context) => const AppPage(
    title: S.updateTitle,
    children: [EmptyState(S.updateMessage)],
  );
}
