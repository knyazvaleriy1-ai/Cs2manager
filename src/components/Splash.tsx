import { useEffect } from 'react';

export default function Splash({ onDone }: { onDone: () => void }) {
  useEffect(() => {
    const t = setTimeout(onDone, 2600);
    const skip = () => onDone();
    window.addEventListener('keydown', skip);
    window.addEventListener('mousedown', skip);
    return () => {
      clearTimeout(t);
      window.removeEventListener('keydown', skip);
      window.removeEventListener('mousedown', skip);
    };
  }, [onDone]);

  return (
    <div className="splash">
      <div className="splash-logo">TARHUN</div>
      <div className="splash-sub">S T U D I O</div>
      <div className="splash-bar"><div /></div>
    </div>
  );
}
