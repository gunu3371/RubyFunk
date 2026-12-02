import { ArrowUpRight } from "lucide-react";
import type { FC, ReactNode } from "react";
import { cn } from "@/lib/utils";
import { m } from "@/paraglide/messages";

const REPOSITORY = "https://github.com/gunu3371/RubyFunk";
const DOCS = {
	configuration: "(reference)/configuration.md",
	"forgot-password": "(guide)/(troubleshooting)/forgot-password.md",
	"own-account": "(guide)/(host)/own-account.md",
	plugins: "(guide)/(host)/plugins.mdx",
	ports: "(reference)/ports.mdx",
	profiles: "(guide)/(host)/profiles.md",
	"troubleshooting-connect": "(guide)/(troubleshooting)/troubleshooting-connect.md",
	"troubleshooting-stream": "(guide)/(troubleshooting)/troubleshooting-stream.md",
	updating: "(guide)/(maintain)/updating.md",
	"virtual-displays": "(guide)/(host)/virtual-displays.md",
	"windows-seats": "(guide)/(host)/windows-seats.md",
} as const;

function docsHref(path: string): string {
	const [slug, anchor] = path.split("#", 2);
	const root = `${REPOSITORY}/tree/main/docs-site/content/docs`;
	if (!slug || !Object.hasOwn(DOCS, slug)) return root;
	const file = DOCS[slug as keyof typeof DOCS];
	return `${REPOSITORY}/blob/main/docs-site/content/docs/${file}${anchor ? `#${anchor}` : ""}`;
}

/** `path` is a docs-site route, optionally with an anchor: `virtual-displays#keep-alive`. */
export const DocsLink: FC<{
	path: string;
	className?: string;
	children?: ReactNode;
}> = ({ path, className, children }) => (
	<a
		href={docsHref(path)}
		target="_blank"
		rel="noreferrer"
		className={cn(
			"inline-flex items-center gap-0.5 underline underline-offset-4 transition-colors hover:text-foreground",
			className,
		)}
	>
		{children ?? m.docs_link()}
		<ArrowUpRight className="size-3 shrink-0" aria-hidden />
	</a>
);
