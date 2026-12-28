'use client';
import { useState } from 'react';
import type { z } from 'zod';
import { fieldErrors, type FieldErrors } from '@dhiya/core';

/** Validates a native form with a shared schema and focuses the first bad field. */
export function useForm<S extends z.ZodType>(schema: S, onValid: (value: z.output<S>) => void) {
  const [errors, setErrors] = useState<FieldErrors>({});
  const onSubmit = (e: React.FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const form = e.currentTarget;
    const result = schema.safeParse(Object.fromEntries(new FormData(form)));
    if (result.success) { setErrors({}); onValid(result.data); return; }
    const next = fieldErrors(result.error);
    setErrors(next);
    form.querySelector<HTMLElement>(Object.keys(next).map((k) => `[name="${k}"]`).join(','))?.focus();
  };
  return { errors, onSubmit };
}
