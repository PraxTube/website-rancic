package main


import "core:fmt"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"


MAX_BLOGS_TO_SHOW :: 3

BLOG_DIR :: "./blog/"
TOC_FILE :: BLOG_DIR + "toc.html"
RECENT_FILE :: "./main/recent-blogs/recent-blogs.html"


Data :: struct {
	file:        string,
	header:      string,
	date:        string,
	description: string,
	image:       string,
}


//- Helper


format_datetime :: proc(input: string) -> string {
	parts := strings.split(input, "-")

	if len(parts) != 3 {
		fmt.println("failed to parse given input datetime:", input)
		return "FAILED TO PARSE DATE"
	}

	year, y_ok := strconv.parse_int(parts[0])
	month, m_ok := strconv.parse_int(parts[1])
	day, d_ok := strconv.parse_int(parts[2])

	if !y_ok || !m_ok || !d_ok {
		return "FAILED TO PARSE DATE"
	}

	months := [?]string {
		"January",
		"February",
		"March",
		"April",
		"May",
		"June",
		"July",
		"August",
		"September",
		"October",
		"November",
		"December",
	}

	if month < 1 || month > 12 || day < 1 || day > 31 {
		return "FAILED TO PARSE DATE"
	}

	return fmt.aprintf("%s %d, %d", months[month - 1], day, year)
}


fetch_files :: proc(directory: string) -> [dynamic]string {
	result := make([dynamic]string)

	d := os.open(directory) or_else panic("")
	entries := os.read_dir(d, -1, context.allocator) or_else panic("")

	for entry in entries {
		name := entry.name
		path := fmt.aprintf("%s/%s", strings.trim_suffix(directory, "/"), name)

		if entry.type == .Directory {
			nested := fetch_files(path)

			for file in nested {
				append(&result, file)
			}

			delete(nested)
		}

		if name == "index.html" {
			parent := strings.trim_suffix(directory, "/")

			// Do not include the root blog index.
			if parent != strings.trim_suffix(BLOG_DIR, "/") {
				append(&result, path)
			}
		}
	}

	return result
}

extract_element :: proc(html, tag: string) -> string {
	opening := fmt.aprintf("<%s", tag)
	closing := fmt.aprintf("</%s>", tag)

	start := strings.index(html, opening)
	if start < 0 {
		return ""
	}

	content_start := strings.index(html[start:], ">")
	if content_start < 0 {
		return ""
	}

	content_start += start + 1

	end := strings.index(html[content_start:], closing)
	if end < 0 {
		return ""
	}

	content := html[content_start:content_start + end]
	return content
}

extract_attribute :: proc(html, tag, attribute: string) -> string {
	opening := fmt.aprintf("<%s", tag)

	start := strings.index(html, opening)
	if start < 0 {
		return ""
	}

	end := strings.index(html[start:], ">")
	if end < 0 {
		return ""
	}

	element := html[start:start + end]

	return get_attribute(element, attribute)
}

extract_attribute_by_id :: proc(html, id, attribute: string) -> string {
	marker := fmt.aprintf("id=\"%s\"", id)

	start := strings.index(html, marker)
	if start < 0 {
		return ""
	}

	element_start := strings.last_index(html[:start], "<")
	if element_start < 0 {
		return ""
	}

	element_end := strings.index(html[start:], ">")
	if element_end < 0 {
		return ""
	}

	element := html[element_start:start + element_end]

	return get_attribute(element, attribute)
}

get_attribute :: proc(element, attribute: string) -> string {
	marker := fmt.aprintf("%s=\"", attribute)

	start := strings.index(element, marker)
	if start < 0 {
		return ""
	}

	start += len(marker)

	end := strings.index(element[start:], "\"")
	if end < 0 {
		return ""
	}

	return element[start:start + end]
}


//- Write


write_blog_toc :: proc(data: []Data) {
	write_html_file(TOC_FILE, data, false)
}

write_recent_blogs :: proc(data: []Data) {
	write_html_file(RECENT_FILE, data, true)
}

write_html_file :: proc(path: string, data: []Data, recent: bool) {
	content := strings.builder_make()

	for d in data {
		file := d.file

		if recent {
			file = fmt.aprintf("blog/%s", d.file)
		}

		strings.write_string(&content, fmt.aprintf("<h3>%s</h3>\n", d.header))

		formatted_date := format_datetime(d.date)
		strings.write_string(
			&content,
			fmt.aprintf("<p class=\"blog-date\"><em>%s</em></p>\n", formatted_date),
		)

		if d.image != "" {
			strings.write_string(
				&content,
				fmt.aprintf(
					"<a href=\"%s\"><img src=\"%s\" alt=\"%s\"></a>\n",
					file,
					d.image,
					d.image,
				),
			)
		}

		strings.write_string(
			&content,
			fmt.aprintf(
				"<p style=\"margin-bottom: 0;\">%s <a href=\"%s\"><em>Read more</em></a></p>\n",
				d.description,
				file,
			),
		)

		strings.write_string(&content, "<div style=\"height: 20px;\"></div>\n")
	}

	body := strings.to_string(content)

	html := fmt.aprintf(
		"<!DOCTYPE html>\n" +
		"<html>\n" +
		"<head>\n" +
		"</head>\n" +
		"<body>\n\n" +
		"%s\n" +
		"</body>\n" +
		"</html>\n",
		body,
	)

	os.write_entire_file(path, transmute([]u8)html) or_else panic("")
}


//- Core


main :: proc() {
	files := fetch_files(BLOG_DIR)

	data := make([dynamic]Data)
	for file in files {
		f := os.open(file) or_else panic(""); defer os.close(f)
		html_u8 := os.read_entire_file(f, context.allocator) or_else panic("failed to read")
		html := string(html_u8)

		header := extract_element(html, "h1")
		description := extract_element(html, "p")
		image := extract_attribute(html, "img", "src")
		date := extract_attribute_by_id(html, "blog-date", "datetime")

		if date == "" {
			date = "NO DATE YET"
		}

		relative_file := strings.trim_prefix(file, BLOG_DIR)
		relative_file = strings.trim_suffix(relative_file, "index.html")

		append(
			&data,
			Data {
				file = relative_file,
				header = header,
				date = date,
				description = description,
				image = image,
			},
		)
	}
	assert(len(data) > 0)

	slice.sort_by(data[:], proc(a, b: Data) -> bool {
		return a.date > b.date
	})

	write_blog_toc(data[:])

	count := min(len(data), MAX_BLOGS_TO_SHOW)
	write_recent_blogs(data[:count])
}
