'use client';
import { useMutation } from '@tanstack/react-query';
import { Share2 } from 'lucide-react';
import { tableImages, type TableImage } from '@/lib/table-image';
import { saveBlob } from './files';
import { useToast } from './toast';
import { Button } from './ui';

/** Shares the list as a picture of a table. Browsers that cannot share files download it instead. */
export function ShareTable({ file, ...table }: TableImage & { file: string }) {
  const toast = useToast();
  const share = useMutation({
    mutationFn: async () => {
      const images = await tableImages(table);
      const files = images.map((b, i) => new File([b], `${file}${images.length > 1 ? `-${i + 1}` : ''}.png`, { type: 'image/png' }));
      if (navigator.canShare?.({ files })) {
        try { await navigator.share({ files, title: table.title }); } catch (e) { if ((e as Error).name !== 'AbortError') throw e; }
        return;
      }
      files.forEach((f) => saveBlob(f, f.name));
      toast('Picture downloaded');
    },
  });
  return <Button variant="secondary" icon={Share2} busy={share.isPending} onClick={() => share.mutate()}>Share</Button>;
}
