import Plugin from '@ckeditor/ckeditor5-core/src/plugin';
import Widget from '@ckeditor/ckeditor5-widget/src/widget';
import { toWidget, toWidgetEditable } from '@ckeditor/ckeditor5-widget/src/utils';
import Element from '@ckeditor/ckeditor5-engine/src/view/element';

import IbexaCustomTagCommand from './custom-tag-command';

const { escapeHTML, escapeHTMLAttribute } = window.ibexa.helpers.text;
const { dangerouslySetInnerHTML } = window.ibexa.helpers.dom;

class IbexaCustomTagEditing extends Plugin {
    static get requires() {
        return [Widget];
    }

    defineSchema() {
        const { schema } = this.editor.model;

        schema.register('customTag', {
            isObject: true,
            allowWhere: '$block',
            allowAttributes: ['customTagName', 'values'],
        });

        schema.register('customTagContent', {
            isBlock: true,
            allowIn: 'customTag',
            allowContentOf: '$root',
        });
    }

    defineConverters() {
        const { customTags } = window.ibexa.richText;
        const { conversion } = this.editor;

        conversion.for('editingDowncast').elementToElement({
            model: 'customTag',
            view: (modelElement, { writer: downcastWriter }) => {
                const customTagName = modelElement.getAttribute('customTagName');
                const container = downcastWriter.createContainerElement('div', {
                    'data-ezelement': 'eztemplate',
                    'data-ezname': customTagName,
                    class: 'ibexa-custom-tag',
                });
                const header = downcastWriter.createUIElement('div', { class: 'ibexa-custom-tag__header' }, function (domDocument) {
                    const domElement = this.toDomElement(domDocument);
                    // a tag can be in a text without being offered by the editor: it is shown with its name then
                    const label = window.ibexa.richText.customTags[customTagName]?.label ?? customTagName;

                    domElement.innerHTML = `
                        <div class="ibexa-custom-tag__header-title" data-cke-tooltip-text="${escapeHTMLAttribute(label)}">
                            ${escapeHTML(label)}
                        </div>
                    `;

                    return domElement;
                });

                downcastWriter.insert(downcastWriter.createPositionAt(container, 0), header);

                return toWidget(container, downcastWriter);
            },
        });

        conversion.for('dataDowncast').elementToElement({
            model: 'customTag',
            view: (modelElement, { writer: downcastWriter }) => {
                const container = downcastWriter.createContainerElement('div', {
                    'data-ezelement': 'eztemplate',
                    'data-ezname': modelElement.getAttribute('customTagName'),
                });
                const values = modelElement.getAttribute('values');
                const config = downcastWriter.createUIElement('span', { 'data-ezelement': 'ezconfig' }, function (domDocument) {
                    const domElement = this.toDomElement(domDocument);

                    const attributesHTMLCode = Object.entries(values).reduce((total, [attributeName, value]) => {
                        const attributeValue = value ?? '';
                        const attributeValueEscaped = escapeHTML(attributeValue);
                        const attributeNameAttributeEscaped = escapeHTMLAttribute(attributeName);

                        const ezvalue = `<span data-ezelement="ezvalue" data-ezvalue-key="${attributeNameAttributeEscaped}">${attributeValueEscaped}</span>`;

                        return `${total}${ezvalue}`;
                    }, '');

                    dangerouslySetInnerHTML(domElement, attributesHTMLCode);

                    return domElement;
                });

                downcastWriter.remove(downcastWriter.createRangeIn(container));

                if (Object.keys(values).length) {
                    downcastWriter.insert(downcastWriter.createPositionAt(container, 0), config);
                }

                return container;
            },
        });

        conversion.for('upcast').elementToElement({
            view: {
                name: 'div',
                attributes: {
                    'data-ezelement': 'eztemplate',
                },
            },
            model: (viewElement, { writer: upcastWriter }) => {
                if (viewElement.getAttribute('data-eztype') === 'style') {
                    return;
                }

                // the values are the second part of a tag, or the first one of a tag without content
                const configElement = [...viewElement.getChildren()].find((child) => child.getAttribute?.('data-ezelement') === 'ezconfig');
                const configValuesIterator = configElement?.getChildren() ?? [];
                const customTagName = viewElement.getAttribute('data-ezname');
                const tagConfig = customTags[customTagName];
                const values = {};

                for (const configValue of configValuesIterator) {
                    if (configValue instanceof Element === false) {
                        continue;
                    }

                    const configName = configValue.getAttribute('data-ezvalue-key');
                    const configAttributes = tagConfig?.attributes ?? {};

                    // the values of a tag that is not offered stay as they are stored
                    if (tagConfig && !Object.prototype.hasOwnProperty.call(configAttributes, configName)) {
                        continue;
                    }

                    const value = (configValue.getChild(0) && configValue.getChild(0).data) || null;

                    values[configValue.getAttribute('data-ezvalue-key')] = value;
                }

                const modelElement = upcastWriter.createElement('customTag', { customTagName, values });

                return modelElement;
            },
        });

        conversion.for('editingDowncast').elementToElement({
            model: 'customTagContent',
            view: (modelElement, { writer: downcastWriter }) => {
                const div = downcastWriter.createEditableElement('div');

                return toWidgetEditable(div, downcastWriter);
            },
        });

        conversion.for('dataDowncast').elementToElement({
            model: 'customTagContent',
            view: {
                name: 'div',
                attributes: {
                    'data-ezelement': 'ezcontent',
                },
            },
        });

        conversion.for('upcast').elementToElement({
            model: 'customTagContent',
            view: {
                name: 'div',
                attributes: {
                    'data-ezelement': 'ezcontent',
                },
            },
        });
    }

    init() {
        this.defineSchema();
        this.defineConverters();

        this.editor.commands.add('insertIbexaCustomTag', new IbexaCustomTagCommand(this.editor));
    }
}

export default IbexaCustomTagEditing;
