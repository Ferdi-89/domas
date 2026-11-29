export type PixelCatVariant = 'peeking' | 'sleeping';

interface PixelCatMascotProps {
  size?: number;
  variant?: PixelCatVariant;
  className?: string;
}

/**
 * Maskot kucing pixel-art hitam-putih DOMAS.
 * Grid integer 16x16 + shapeRendering="crispEdges" agar tajam saat di-zoom.
 * Badan hitam pekat, mata kotak putih + pupil hitam, hidung putih, kumis tipis.
 */
export default function PixelCatMascot({
  size = 32,
  variant = 'peeking',
  className = '',
}: PixelCatMascotProps) {
  const classes = ['pixel-cat-mascot', variant, className].filter(Boolean).join(' ');

  return (
    <svg
      className={classes}
      width={size}
      height={size}
      viewBox="0 0 16 16"
      xmlns="http://www.w3.org/2000/svg"
      shapeRendering="crispEdges"
      role="img"
      aria-label="Maskot kucing pixel hitam DOMAS"
      focusable={false}
      style={{ imageRendering: 'pixelated', shapeRendering: 'crispEdges' }}
    >
      {/* Telinga runcing kiri */}
      <rect x="1" y="1" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="1" y="2" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="2" y="2" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="3" y="1" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="3" y="2" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="3" y="3" width="1" height="1" fill="#0b0b0f" stroke="none" />

      {/* Telinga runcing kanan */}
      <rect x="11" y="1" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="11" y="2" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="11" y="3" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="12" y="2" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="13" y="1" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="13" y="2" width="1" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="14" y="1" width="1" height="1" fill="#0b0b0f" stroke="none" />

      {/* Kepala */}
      <rect x="1" y="3" width="13" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="0" y="4" width="15" height="4" fill="#0b0b0f" stroke="none" />

      {/* Badan + duduk/mengintip */}
      {variant === 'sleeping' ? (
        <>
          <rect x="1" y="8" width="14" height="5" fill="#0b0b0f" stroke="none" />
          <rect x="2" y="12" width="12" height="1" fill="#0b0b0f" stroke="none" />
          <rect x="3" y="13" width="10" height="1" fill="#0b0b0f" stroke="none" />
          <rect x="4" y="9" width="8" height="1" fill="#0b0b0f" stroke="none" />
        </>
      ) : (
        <>
          <rect x="1" y="8" width="13" height="4" fill="#0b0b0f" stroke="none" />
          <rect x="2" y="11" width="11" height="1" fill="#0b0b0f" stroke="none" />
          <rect x="3" y="12" width="9" height="1" fill="#0b0b0f" stroke="none" />
          <rect x="1" y="11" width="2" height="1" fill="#0b0b0f" stroke="none" />
          <rect x="12" y="11" width="3" height="1" fill="#0b0b0f" stroke="none" />
          <rect x="12" y="8" width="3" height="2" fill="#0b0b0f" stroke="none" />
        </>
      )}

      {/* Ekor */}
      <rect x="13" y="8" width="2" height="1" fill="#0b0b0f" stroke="none" />
      <rect x="14" y="9" width="1" height="2" fill="#0b0b0f" stroke="none" />

      {/* Mata kotak putih + pupil hitam */}
      {variant === 'sleeping' ? (
        <>
          <rect x="3" y="5" width="3" height="1" fill="#ffffff" stroke="none" />
          <rect x="9" y="5" width="3" height="1" fill="#ffffff" stroke="none" />
          <rect x="4" y="4" width="1" height="1" fill="#ffffff" stroke="none" />
          <rect x="10" y="4" width="1" height="1" fill="#ffffff" stroke="none" />
        </>
      ) : (
        <>
          <rect x="3" y="5" width="3" height="2" fill="#ffffff" stroke="none" />
          <rect x="9" y="5" width="3" height="2" fill="#ffffff" stroke="none" />
          <rect x="4" y="5" width="1" height="2" fill="#0b0b0f" stroke="none" />
          <rect x="10" y="5" width="1" height="2" fill="#0b0b0f" stroke="none" />
          <rect x="3" y="5" width="1" height="1" fill="#ffffff" stroke="none" />
          <rect x="9" y="5" width="1" height="1" fill="#ffffff" stroke="none" />
        </>
      )}

      {/* Hidung putih kecil */}
      <rect x="7" y="7" width="2" height="1" fill="#ffffff" stroke="none" />

      {/* Kumis tipis */}
      <rect x="0" y="8" width="3" height="1" fill="#ffffff" stroke="none" />
      <rect x="12" y="8" width="4" height="1" fill="#ffffff" stroke="none" />
      <rect x="1" y="9" width="2" height="1" fill="#ffffff" stroke="none" />
      <rect x="12" y="9" width="3" height="1" fill="#ffffff" stroke="none" />
      <rect x="7" y="8" width="1" height="1" fill="#ffffff" stroke="none" />
    </svg>
  );
}
