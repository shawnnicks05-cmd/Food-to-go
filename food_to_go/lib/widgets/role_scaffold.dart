import 'package:material_ui/material_ui.dart';

class RoleScaffold extends StatelessWidget {
  const RoleScaffold({
    super.key,
    required this.appBar,
    required this.navigation,
    required this.body,
  });

  final AppBar appBar;
  final Widget Function(BuildContext context, VoidCallback close) navigation;
  final Widget body;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 1000;
      return Scaffold(
        appBar: appBar,
        drawer: wide
            ? null
            : Drawer(
                child: Builder(
                  builder: (context) =>
                      navigation(context, Scaffold.of(context).closeDrawer),
                ),
              ),
        body: wide
            ? Row(
                children: [
                  SizedBox(
                    width: 248,
                    child: Material(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      child: navigation(context, () {}),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: body),
                ],
              )
            : body,
      );
    },
  );
}
