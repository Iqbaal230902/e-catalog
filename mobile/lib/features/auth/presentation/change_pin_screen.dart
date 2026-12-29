import '../../../shared/ui.dart';

class ChangePinScreen extends StatelessWidget {
  const ChangePinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: S.changePin,
      bottom: PrimaryButton(
        label: S.save,
        onPressed: () => showSaved(context, S.saved),
      ),
      children: const [
        LabeledField(label: S.currentPin, isPin: true),
        LabeledField(label: S.newPin, isPin: true),
        LabeledField(label: S.repeatPin, isPin: true),
        Notice(text: S.changePinNote),
      ],
    );
  }
}
