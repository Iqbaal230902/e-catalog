import '../../../shared/ui.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  int _step = 1;
  String _zone = S.timezones.first;

  @override
  Widget build(BuildContext context) {
    final isFirst = _step == 1;
    return PopScope(
      canPop: isFirst,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 1);
      },
      child: AppPage(
        key: ValueKey(_step),
        title: S.registerWarung,
        bottom: PrimaryButton(
          label: isFirst ? S.next : S.finishRegister,
          onPressed: isFirst
              ? () => setState(() => _step = 2)
              : () => context.go(Routes.home),
        ),
        children: [
          Muted(S.registerStep(_step)),
          const SizedBox(height: AppSpace.sm),
          LinearProgressIndicator(value: _step / 2),
          const SizedBox(height: AppSpace.xl),
          if (isFirst) ...[
            const LabeledField(label: S.warungName, hint: S.warungNameHint),
            const LabeledField(label: S.ownerName),
            Text(S.timezone, style: context.text.bodySmall),
            const SizedBox(height: AppSpace.xs),
            ChoiceChips(
              options: S.timezones,
              selected: _zone,
              wrap: true,
              onSelected: (zone) => setState(() => _zone = zone),
            ),
          ] else ...[
            const LabeledField(
              label: S.phone,
              hint: S.phoneHint,
              keyboardType: TextInputType.phone,
            ),
            const Notice(text: S.checkPhone),
            const SizedBox(height: AppSpace.lg),
            const LabeledField(label: S.createPin, isPin: true),
            const LabeledField(label: S.repeatPin, isPin: true),
          ],
        ],
      ),
    );
  }
}
