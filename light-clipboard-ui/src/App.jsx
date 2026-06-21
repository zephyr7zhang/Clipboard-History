import { useMemo, useState } from "react";
import {
  ClipboardList,
  Cloud,
  Copy,
  FileText,
  Image as ImageIcon,
  Pencil,
  Pin,
  Search,
  Settings,
  Trash2,
  X,
} from "lucide-react";

const initialItems = [
  {
    id: 1,
    type: "text",
    pinned: true,
    title: "常用邮箱：support@lightclip.app",
    time: "今天 14:25",
  },
  {
    id: 2,
    type: "text",
    pinned: false,
    title: "轻剪贴板是一款轻量、快速的剪贴板历史工具，帮你高效管理复制内容。",
    time: "今天 14:20",
  },
  {
    id: 3,
    type: "image",
    pinned: false,
    title: "发票、报销",
    time: "今天 13:58",
    note: "增值税普通发票",
    image:
      "https://images.unsplash.com/photo-1554224155-6726b3ff858f?auto=format&fit=crop&w=420&q=80",
  },
  {
    id: 4,
    type: "text",
    pinned: false,
    title: "会议时间：5月22日（周四）10:00-11:00",
    time: "今天 10:47",
  },
  {
    id: 5,
    type: "text",
    pinned: false,
    title: "昨天 22:15 复制的客户地址和联系电话，准备粘贴到报销单里。",
    time: "昨天 22:15",
  },
];

function IconButton({ label, tone = "default", children, onClick }) {
  return (
    <button className={`icon-button ${tone}`} type="button" aria-label={label} title={label} onClick={onClick}>
      {children}
    </button>
  );
}

function TypeBadge({ type }) {
  const Icon = type === "image" ? ImageIcon : FileText;
  return (
    <div className={`type-badge ${type}`}>
      <Icon size={26} strokeWidth={1.8} />
    </div>
  );
}

function ClipboardRow({ item, onCopy, onPin, onDelete, onEditNote }) {
  return (
    <article className={`clip-row ${item.pinned ? "is-pinned" : ""}`}>
      {item.type === "image" ? (
        <img className="thumb" src={item.image} alt={item.title} />
      ) : (
        <TypeBadge type={item.type} />
      )}

      <div className="clip-content">
        <p className="clip-title">{item.title}</p>
        {item.type === "image" && <p className="clip-note">{item.note}</p>}
        <span className="clip-time">{item.time}</span>
      </div>

      <div className="row-actions">
        <IconButton label="复制" onClick={() => onCopy(item)}>
          <Copy size={22} />
        </IconButton>
        <IconButton label={item.pinned ? "取消置顶" : "置顶"} tone={item.pinned ? "accent" : "default"} onClick={() => onPin(item.id)}>
          <Pin size={22} fill={item.pinned ? "currentColor" : "none"} />
        </IconButton>
        {item.type === "image" && (
          <IconButton label="编辑备注" tone="accent-soft" onClick={() => onEditNote(item.id)}>
            <Pencil size={22} />
          </IconButton>
        )}
        <IconButton label="删除" tone="danger" onClick={() => onDelete(item.id)}>
          <Trash2 size={22} />
        </IconButton>
      </div>
    </article>
  );
}

export function App() {
  const [items, setItems] = useState(initialItems);
  const [query, setQuery] = useState("");
  const [toast, setToast] = useState("");
  const [collapsed, setCollapsed] = useState({ pinned: false, recent: false });

  const filteredItems = useMemo(() => {
    const keyword = query.trim().toLowerCase();
    if (!keyword) return items;
    return items.filter((item) =>
      [item.title, item.note, item.time].filter(Boolean).some((value) => value.toLowerCase().includes(keyword))
    );
  }, [items, query]);

  const pinned = filteredItems.filter((item) => item.pinned);
  const recent = filteredItems.filter((item) => !item.pinned);

  const showToast = (message) => {
    setToast(message);
    window.clearTimeout(showToast.timer);
    showToast.timer = window.setTimeout(() => setToast(""), 1700);
  };

  const handleCopy = (item) => {
    navigator.clipboard?.writeText(item.title).catch(() => undefined);
    showToast("已复制");
  };

  const handlePin = (id) => {
    setItems((current) => current.map((item) => (item.id === id ? { ...item, pinned: !item.pinned } : item)));
  };

  const handleDelete = (id) => {
    if (window.confirm("确定删除这条记录吗？")) {
      setItems((current) => current.filter((item) => item.id !== id));
      showToast("已删除");
    }
  };

  const handleEditNote = (id) => {
    const target = items.find((item) => item.id === id);
    const next = window.prompt("编辑图片备注", target?.title ?? "");
    if (next && next.trim()) {
      setItems((current) => current.map((item) => (item.id === id ? { ...item, title: next.trim() } : item)));
      showToast("备注已更新");
    }
  };

  return (
    <main className="stage">
      <section className="clipboard-panel" aria-label="轻剪贴板">
        <header className="panel-header">
          <div className="brand">
            <div className="app-icon">
              <ClipboardList size={34} strokeWidth={2.2} />
            </div>
            <h1>Zephyr</h1>
          </div>

          <label className="search-box">
            <Search size={28} />
            <input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="搜索文字、图片备注..." />
            {query && (
              <button type="button" aria-label="清空搜索" onClick={() => setQuery("")}>
                <X size={18} />
              </button>
            )}
          </label>

          <IconButton label="设置">
            <Settings size={30} />
          </IconButton>
        </header>

        <div className="list-area">
          <section className="clip-section">
            <button className="section-title" type="button" onClick={() => setCollapsed((state) => ({ ...state, pinned: !state.pinned }))}>
              <span>
                <Pin size={27} fill="currentColor" />
                置顶
              </span>
              <span className={collapsed.pinned ? "chevron collapsed" : "chevron"} />
            </button>
            {!collapsed.pinned && pinned.map((item) => (
              <ClipboardRow key={item.id} item={item} onCopy={handleCopy} onPin={handlePin} onDelete={handleDelete} onEditNote={handleEditNote} />
            ))}
          </section>

          <section className="clip-section recent-section">
            <button className="section-title" type="button" onClick={() => setCollapsed((state) => ({ ...state, recent: !state.recent }))}>
              <span>
                <span className="clock-icon" />
                最近
              </span>
              <span className={collapsed.recent ? "chevron collapsed" : "chevron"} />
            </button>
            {!collapsed.recent && recent.map((item) => (
              <ClipboardRow key={item.id} item={item} onCopy={handleCopy} onPin={handlePin} onDelete={handleDelete} onEditNote={handleEditNote} />
            ))}
            {!filteredItems.length && <p className="empty-state">没有找到相关内容</p>}
          </section>
        </div>

        <footer className="panel-footer">
          <Cloud size={26} />
          <span>保存 3 天 · 置顶内容永不过期</span>
        </footer>

        {toast && <div className="toast">{toast}</div>}
      </section>
    </main>
  );
}
