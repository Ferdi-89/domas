import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum InisiatorMascot {
  tidur('assets/mascots/07_kucing_tidur.svg', 'Kucing Tidur'),
  pegangKoin('assets/mascots/08_kucing_pegang_koin.svg', 'Kucing Pegang Koin'),
  peeking('assets/mascots/09_kucing_peeking.svg', 'Kucing Mengintip'),
  hitamPetak(
    'assets/mascots/10_maskot_kucing_hitam_petak.svg',
    'Maskot Kucing Hitam Petak',
  );

  const InisiatorMascot(this.assetPath, this.semanticLabel);

  final String assetPath;
  final String semanticLabel;
}

/// Merender aset SVG maskot kucing petak INISIATOR.
class MascotWidget extends StatelessWidget {
  const MascotWidget({
    super.key,
    required this.mascot,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  final InisiatorMascot mascot;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      mascot.assetPath,
      width: width,
      height: height,
      fit: fit,
      semanticsLabel: mascot.semanticLabel,
    );
  }
}
