// Test plugin — exercises the full app.* host API surface against
// a fictional novel site `https://example-novels.test`.
//
// Used by Phase 2.8 integration tests. The fixture HTML files in this
// directory cover each scraping method; the test mocks `app.request`
// (via Dio interceptor) to return the right fixture for each URL.

const Source = {
    id: 'test_source',
    name: 'Test Source',
    lang: 'en',
    version: '1.0.0',
    nsfw: false,
    baseUrl: 'https://example-novels.test',

    async getPopular(page) {
        const html = await app.request(`${this.baseUrl}/popular?page=${page}`);
        return await this._parseList(html);
    },

    async getLatest(page) {
        const html = await app.request(`${this.baseUrl}/latest?page=${page}`);
        return await this._parseList(html);
    },

    async search(query, page) {
        const html = await app.request(
            `${this.baseUrl}/search?q=${encodeURIComponent(query)}&page=${page}`
        );
        return await this._parseList(html);
    },

    async getNovelDetails(novelUrl) {
        const html = await app.request(novelUrl);
        const doc = await app.parseHtml(html);

        const titleEl = await doc.querySelector('h1.novel-title');
        const title = titleEl ? app.utils.cleanText(await titleEl.text()) : '';

        const authorEl = await doc.querySelector('.novel-author');
        const author = authorEl
            ? app.utils.cleanText(await authorEl.text())
            : null;

        const descEl = await doc.querySelector('.novel-description');
        const description = descEl
            ? app.utils.cleanText(await descEl.text())
            : null;

        const coverEl = await doc.querySelector('img.novel-cover');
        const coverSrc = coverEl ? await coverEl.attr('src') : null;
        const coverUrl = coverSrc
            ? app.utils.absoluteUrl(this.baseUrl, coverSrc)
            : null;

        const statusEl = await doc.querySelector('.novel-status');
        const statusText = statusEl
            ? (await statusEl.text()).toLowerCase().trim()
            : 'unknown';
        const status = ['ongoing', 'completed', 'hiatus'].includes(statusText)
            ? statusText
            : 'unknown';

        const genreEls = await doc.querySelectorAll('.novel-genre');
        const genres = [];
        for (const el of genreEls) {
            genres.push(app.utils.cleanText(await el.text()));
        }

        const chapterEls = await doc.querySelectorAll('.chapter-list .chapter');
        const chapters = [];
        for (let i = 0; i < chapterEls.length; i++) {
            const ch = chapterEls[i];
            const linkEl = await ch.querySelector('a');
            const chHref = linkEl ? await linkEl.attr('href') : '';
            const nameEl = await ch.querySelector('.chapter-name');
            const name = nameEl
                ? app.utils.cleanText(await nameEl.text())
                : '';
            const dateEl = await ch.querySelector('.chapter-date');
            const dateUpload = dateEl
                ? app.utils.parseDate(await dateEl.text())
                : null;

            chapters.push({
                url: app.utils.absoluteUrl(this.baseUrl, chHref),
                name: name,
                chapterNumber: i + 1,
                dateUpload: dateUpload,
            });
        }

        return {
            title: title,
            author: author,
            description: description,
            coverUrl: coverUrl,
            status: status,
            genres: genres,
            chapters: chapters,
        };
    },

    async getChapter(chapterUrl) {
        const html = await app.request(chapterUrl);
        const doc = await app.parseHtml(html);

        const paragraphs = [];
        const pEls = await doc.querySelectorAll('.chapter-content p');
        for (const p of pEls) {
            const text = app.utils.cleanText(await p.text());
            if (text) paragraphs.push(text);
        }

        return { paragraphs: paragraphs };
    },

    // Internal helper — not part of the contract, just dedup'ing
    // the parse logic between getPopular / getLatest / search.
    async _parseList(html) {
        const doc = await app.parseHtml(html);
        const cards = await doc.querySelectorAll('.novel-card');

        const items = [];
        for (const card of cards) {
            const linkEl = await card.querySelector('a');
            const href = linkEl ? await linkEl.attr('href') : '';
            const titleEl = await card.querySelector('.title');
            const title = titleEl
                ? app.utils.cleanText(await titleEl.text())
                : '';
            const coverEl = await card.querySelector('img');
            const coverSrc = coverEl ? await coverEl.attr('src') : null;

            items.push({
                url: app.utils.absoluteUrl(this.baseUrl, href),
                title: title,
                coverUrl: coverSrc
                    ? app.utils.absoluteUrl(this.baseUrl, coverSrc)
                    : null,
            });
        }
        return items;
    },
};

module.exports = Source;
