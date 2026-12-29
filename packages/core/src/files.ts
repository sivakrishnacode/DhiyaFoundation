export const MAX_FILE_BYTES = 10 * 1024 * 1024;

const TYPES: Record<string, string> = {
  jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webp: 'image/webp', heic: 'image/heic', pdf: 'application/pdf',
};
/** The types the database and the storage bucket accept. */
export const mimeTypeFor = (name: string): string | undefined => TYPES[name.split('.').at(-1)!.toLowerCase()];

/** A chosen file that is not uploaded yet. The id is fixed, so a retry cannot add it twice. */
export interface PickedFile { id: string; name: string; mimeType: string; body: Blob }
