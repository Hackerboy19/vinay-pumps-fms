import { getDictionary } from "@/lib/i18n/dictionaries";
import { sections, type SectionKey } from "@/lib/nav";

/**
 * What a section shows until its real screen is built: its name, what it will
 * hold, and the phase that builds it. Each one is replaced by the real screen
 * in that phase.
 */
export async function SectionPlaceholder({ section }: { section: SectionKey }) {
  const t = await getDictionary();
  const entry = sections.find((candidate) => candidate.key === section)!;
  const words = t.sections[section];

  return (
    <div className="mx-auto flex w-full max-w-3xl flex-col gap-4">
      <div className="flex flex-col gap-1">
        <h1 className="text-[22px] leading-tight font-semibold tracking-[-0.01em]">{words.title}</h1>
        <p className="text-muted">{words.summary}</p>
      </div>
      <div className="rounded-[10px] border border-line bg-surface p-[18px] shadow-card">
        <p className="font-medium">{t.shell.notBuilt}</p>
        <p className="mt-1 text-sm text-muted">
          {t.shell.plannedIn} {t.phases[entry.phase]}
        </p>
      </div>
    </div>
  );
}
