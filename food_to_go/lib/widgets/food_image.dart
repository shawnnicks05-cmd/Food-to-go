import 'package:material_ui/material_ui.dart';

class FoodImage extends StatelessWidget {
  final String imageUrl;
  final double height;
  final double width;

  const FoodImage({
    super.key,
    required this.imageUrl,
    this.height = 120,
    this.width = double.infinity,
    this.placeholderIcon = Icons.restaurant_menu,
  });

  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = SizedBox(
      height: height,
      width: width,
      child: ColoredBox(
        color: colors.primaryContainer,
        child: Center(
          child: Icon(
            placeholderIcon,
            size: height < 64 ? 22 : 36,
            color: colors.onPrimaryContainer,
          ),
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: imageUrl.trim().isEmpty
          ? placeholder
          : Image.network(
              imageUrl,
              height: height,
              width: width,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => placeholder,
            ),
    );
  }
}
