'use client';
import { useEffect, useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { Camera, Download, FileText, Image as ImageIcon, Images, Trash2, X, type LucideIcon } from 'lucide-react';
import { MAX_FILE_BYTES, formatDateTime, mimeTypeFor, newRequestId, type Attachment, type AttachmentKind, type PickedFile } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useToast } from './toast';
import { ConfirmDelete, IconButton, LoadError, Modal, Skeleton, buttonClass } from './ui';

const IMAGES = 'image/jpeg,image/png,image/webp,image/heic,.heic';

/** Camera, photos and PDF buttons. Photos and PDFs allow several at once, unless `single`. */
export function AddFiles({ onPick, disabled, photosOnly, single }: { onPick: (files: PickedFile[]) => void; disabled?: boolean; photosOnly?: boolean; single?: boolean }) {
  const toast = useToast();
  const pick = (e: React.ChangeEvent<HTMLInputElement>) => {
    const chosen = [...(e.target.files ?? [])];
    e.target.value = ''; // lets the same file be chosen again
    const usable = chosen.filter((f) => mimeTypeFor(f.name) && !(photosOnly && mimeTypeFor(f.name) === 'application/pdf') && f.size > 0 && f.size <= MAX_FILE_BYTES);
    if (usable.length < chosen.length) toast(`Some files were not added. Use photos${photosOnly ? '' : ' or PDFs'} up to 10 MB each.`, 'error');
    if (usable.length) onPick(usable.map((f) => ({ id: newRequestId(), name: f.name.slice(-200), mimeType: mimeTypeFor(f.name)!, body: f })));
  };
  const button = (label: string, Icon: LucideIcon, className: string, input: React.ComponentProps<'input'>) => (
    <label className={`${buttonClass('secondary')} cursor-pointer has-[:disabled]:opacity-60 has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-brand ${className}`}>
      <Icon size={18} aria-hidden />{label}
      <input type="file" className="sr-only" disabled={disabled} onChange={pick} {...input} />
    </label>
  );
  return (
    <div className="flex flex-wrap gap-2">
      {/* With a mouse there is no camera to open; the browser would show a file chooser. */}
      {button('Camera', Camera, 'pointer-fine:hidden', { accept: 'image/*', capture: 'environment' })}
      {button(single ? 'Photo' : 'Photos', Images, '', { accept: IMAGES, multiple: !single })}
      {!photosOnly && button('PDF', FileText, '', { accept: 'application/pdf,.pdf', multiple: true })}
    </div>
  );
}

function Thumb({ file }: { file: PickedFile }) {
  const [url, setUrl] = useState('');
  useEffect(() => {
    const next = URL.createObjectURL(file.body);
    setUrl(next);
    return () => URL.revokeObjectURL(next);
  }, [file]);
  // eslint-disable-next-line @next/next/no-img-element
  return url ? <img src={url} alt="" className="size-10 rounded-lg object-cover" /> : null;
}

/** The file part of a form: the buttons and what was chosen so far. */
export function FileField({ files, onChange, disabled }: { files: PickedFile[]; onChange: (files: PickedFile[]) => void; disabled?: boolean }) {
  return (
    <div role="group" aria-label="Photos and PDFs">
      <p className="mb-1.5 text-sm font-medium">Photos and PDFs (optional)</p>
      <AddFiles disabled={disabled} onPick={(more) => onChange([...files, ...more])} />
      {files.length > 0 && <ul className="mt-2 divide-y divide-line">{files.map((f) => (
        <li key={f.id} className="flex items-center gap-3 py-1.5">
          {f.mimeType === 'application/pdf' ? <span className="grid size-10 place-items-center text-debit"><FileText size={20} aria-hidden /></span> : <Thumb file={f} />}
          <span className="min-w-0 flex-1 truncate text-sm">{f.name}</span>
          <IconButton label={`Remove ${f.name}`} icon={X} disabled={disabled} onClick={() => onChange(files.filter((o) => o.id !== f.id))} />
        </li>
      ))}</ul>}
    </div>
  );
}

export function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = Object.assign(document.createElement('a'), { href: url, download: name });
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 60_000);
}

/** Saved files of a customer, or of one entry: add, open, download and delete. The other kinds hold photos only. */
export function Attachments({ customerId, entryId, kind = 'file' }: { customerId: string; entryId?: string; kind?: AttachmentKind }) {
  const photosOnly = kind !== 'file';
  const single = kind === 'registration';
  const toast = useToast();
  const [photo, setPhoto] = useState<{ name: string; url: string } | null>(null);
  const [deleting, setDeleting] = useState<Attachment | null>(null);
  const list = useQuery({ queryKey: ['attachments', customerId, entryId ?? 'all', kind], queryFn: () => getApi().attachments(customerId, entryId, kind) });
  const add = useMutation({
    mutationFn: async (files: PickedFile[]) => {
      try { for (const f of files) await getApi().uploadAttachment(customerId, f, entryId, kind); }
      catch (e) { void list.refetch(); throw e; } // earlier files of the batch may be saved
    },
    onSuccess: (_, files) => toast(files.length === 1 ? 'File added' : `${files.length} files added`),
  });
  const open = useMutation({
    mutationFn: async ({ file, tab }: { file: Attachment; tab: Window | null }) => {
      try {
        const url = await getApi().attachmentUrl(file);
        if (tab) tab.location.href = url; else setPhoto({ name: file.name, url });
      } catch (e) { tab?.close(); throw e; }
    },
  });
  const download = useMutation({ mutationFn: async (file: Attachment) => saveBlob(await getApi().downloadAttachment(file), file.name) });
  const remove = useMutation({
    mutationFn: (file: Attachment) => getApi().deleteAttachment(file),
    onSuccess: () => { toast('File deleted'); setDeleting(null); },
  });
  const isPdf = (a: Attachment) => a.mime_type === 'application/pdf';
  const onOpen = (file: Attachment) => {
    // The tab has to open during the click, or the browser blocks it.
    const tab = isPdf(file) ? window.open('', '_blank') : null;
    if (tab) tab.opener = null;
    open.mutate({ file, tab });
  };
  return (
    <div>
      {!(single && list.data?.length) && <AddFiles disabled={add.isPending || (single && !list.data)} photosOnly={photosOnly} single={single} onPick={(files) => add.mutate(files)} />}
      {add.isPending && <p role="status" className="mt-2 text-sm text-muted">Uploading…</p>}
      {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <Skeleton className="mt-3 h-11" /> : list.data.length === 0
        ? <p className="mt-3 text-sm text-muted">{single ? 'No photo yet.' : photosOnly ? 'No photos yet.' : 'No photos or PDFs yet.'}</p> : (
        <ul className="mt-2 divide-y divide-line">{list.data.map((a) => (
          <li key={a.id} className="flex items-center gap-1 py-1">
            <button type="button" onClick={() => onOpen(a)} className="flex min-h-11 min-w-0 flex-1 items-center gap-3 text-left hover:text-brand">
              {isPdf(a) ? <FileText size={20} aria-hidden className="shrink-0 text-debit" /> : <ImageIcon size={20} aria-hidden className="shrink-0 text-brand" />}
              <span className="min-w-0"><span className="block truncate text-sm font-medium">{a.name}</span><span className="tnum block text-sm text-muted">{formatDateTime(a.created_at)}</span></span>
            </button>
            <IconButton label={`Download ${a.name}`} icon={Download} disabled={download.isPending} onClick={() => download.mutate(a)} />
            <IconButton label={`Delete ${a.name}`} icon={Trash2} onClick={() => setDeleting(a)} />
          </li>
        ))}</ul>
      )}
      {photo && <Modal title={photo.name} onClose={() => setPhoto(null)}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={photo.url} alt={photo.name} className="mx-auto max-h-[75dvh] rounded-lg" />
      </Modal>}
      {deleting && <ConfirmDelete title="Delete this file?" body={`${deleting.name} will be deleted. You cannot undo this.`} busy={remove.isPending} onConfirm={() => remove.mutate(deleting)} onClose={() => setDeleting(null)} />}
    </div>
  );
}
