
interface TypographyText {
    children: string;
}

/**
 * Use for titles
 * @param props Pass in the text to display as the inner child for the component
 * @returns The largest available heading
 */
export function Title(props: TypographyText) {
    return <h1 className="primary-text px-2 text-2xl">{props.children}</h1>
}

/**
 * Returns a span tag for more uniform formatting
 * @param props Pass in the text to display as the inner child for the component
 * @returns Formats regular text in a <span/> tag
 */
export function Text(props: TypographyText) {
    return <span className="">{props.children}</span>
}