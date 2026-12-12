import React, { useEffect, useState } from 'react';
import { motion } from 'framer-motion';
import {
  MagnifyingGlassIcon,
  FunnelIcon,
  PlusIcon,
  BookOpenIcon,
  VideoCameraIcon,
  DocumentTextIcon,
  LinkIcon,
  AcademicCapIcon,
  StarIcon,
  EyeIcon,
  ArrowDownTrayIcon,
  XMarkIcon
} from '@heroicons/react/24/outline';
import { Button } from '../ui/Button';
import { Modal } from '../ui/Modal';
import ResourceService, { ResourceListItem, CreateResourceDto } from '../../services/resourceService';

const resourceTypes = [
  { value: '', label: 'All Types' },
  { value: 'book', label: 'Books' },
  { value: 'video', label: 'Videos' },
  { value: 'article', label: 'Articles' },
  { value: 'document', label: 'Documents' },
  { value: 'link', label: 'Links' },
  { value: 'course', label: 'Courses' },
  { value: 'tutorial', label: 'Tutorials' }
];

const levels = ['beginner', 'intermediate', 'advanced', 'all'];

const AddResourceForm: React.FC<{ onClose: () => void; onSaved: () => void }> = ({ onClose, onSaved }) => {
  const [form, setForm] = useState({ title: '', type: 'link', subject: '', level: 'all', url: '', description: '' });
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const set = (k: string, v: string) => setForm((f) => ({ ...f, [k]: v }));

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErr('');
    if (!form.title.trim() || !form.subject.trim()) return setErr('Title and subject are required');
    if (form.url && !/^https?:\/\//i.test(form.url)) return setErr('The link must start with http:// or https://');
    setBusy(true);
    try {
      await ResourceService.create({
        title: form.title.trim(),
        type: form.type,
        subject: form.subject.trim(),
        level: form.level,
        url: form.url.trim() || undefined,
        description: form.description.trim() || undefined
      });
      onSaved();
    } catch (e2) {
      setErr(e2 instanceof Error ? e2.message : 'Could not save the resource');
    } finally {
      setBusy(false);
    }
  };

  const field = 'w-full border border-gray-300 rounded-lg px-3 py-2 text-sm';
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4">
      <form onSubmit={submit} className="bg-white rounded-lg shadow-xl w-full max-w-lg p-5 space-y-3">
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-semibold text-gray-900">Add a resource</h2>
          <button type="button" onClick={onClose} aria-label="Close" className="text-gray-500 hover:text-gray-800">
            <XMarkIcon className="h-5 w-5" />
          </button>
        </div>
        {err && <div className="p-2 rounded bg-red-50 text-red-700 text-sm">{err}</div>}
        <input className={field} placeholder="Title" value={form.title} onChange={(e) => set('title', e.target.value)} />
        <div className="grid grid-cols-2 gap-3">
          <select className={field} value={form.type} onChange={(e) => set('type', e.target.value)}>
            {resourceTypes.filter((t) => t.value).map((t) => (
              <option key={t.value} value={t.value}>{t.label}</option>
            ))}
          </select>
          <select className={field} value={form.level} onChange={(e) => set('level', e.target.value)}>
            {levels.map((l) => (
              <option key={l} value={l}>{l}</option>
            ))}
          </select>
        </div>
        <input className={field} placeholder="Subject (e.g. Mathematics)" value={form.subject} onChange={(e) => set('subject', e.target.value)} />
        <input className={field} placeholder="Link, e.g. https://..." value={form.url} onChange={(e) => set('url', e.target.value)} />
        <textarea className={field} rows={3} placeholder="Short description (optional)" value={form.description} onChange={(e) => set('description', e.target.value)} />
        <div className="flex justify-end gap-2">
          <Button type="button" variant="outline" onClick={onClose}>Cancel</Button>
          <Button type="submit" disabled={busy}>{busy ? 'Saving…' : 'Save'}</Button>
        </div>
      </form>
    </div>
  );
};

export const ResourcesPage: React.FC = () => {
  const [resources, setResources] = useState<ResourceListItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [filters, setFilters] = useState({
    type: '',
    level: '',
    subject: '',
    sort: '-createdAt'
  });
  const [showFilters, setShowFilters] = useState(false);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [error, setError] = useState('');

  useEffect(() => {
    loadResources();
  }, [searchTerm, filters, page]);

  const loadResources = async () => {
    try {
      setLoading(true);
      const data = await ResourceService.list({
        search: searchTerm,
        ...filters,
        page,
        limit: 12
      });
      setResources(data.docs);
      setTotalPages(data.pages);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load resources');
    } finally {
      setLoading(false);
    }
  };

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
  };

  const handleFilterChange = (key: string, value: string) => {
    setFilters(prev => ({ ...prev, [key]: value }));
    setPage(1);
  };

  const ResourceCard: React.FC<{ resource: ResourceListItem }> = ({ resource }) => {
    const link = resource.url || resource.fileUrl || '';
    const openResource = () => {
      ResourceService.get(resource._id).catch(() => {}); // counts the view
    };
    const openCard = (e: React.SyntheticEvent) => {
      if ((e.target as HTMLElement).closest('a')) return; // links handle themselves
      if (!link) return;
      openResource();
      window.open(link, '_blank', 'noopener,noreferrer');
    };
    return (
    <motion.div
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      role={link ? 'link' : undefined}
      tabIndex={link ? 0 : undefined}
      onClick={openCard}
      onKeyDown={(e) => e.key === 'Enter' && openCard(e)}
      className={`bg-white rounded-lg shadow-sm border border-gray-200 overflow-hidden hover:shadow-md transition-all ${link ? 'cursor-pointer hover:border-blue-300 focus:outline-none focus:ring-2 focus:ring-blue-500' : ''}`}
    >
      {resource.thumbnailUrl ? (
        <div className="h-48 overflow-hidden bg-gray-100">
          <img src={resource.thumbnailUrl} alt={resource.title} className="w-full h-full object-cover" />
        </div>
      ) : (
        <div className="h-48 bg-gradient-to-br from-blue-50 to-purple-50 flex items-center justify-center">
          <BookOpenIcon className="h-16 w-16 text-gray-400" />
        </div>
      )}
      
      <div className="p-4">
        <div className="flex items-start justify-between mb-2">
          <h3 className="text-lg font-semibold text-gray-900 line-clamp-2 flex-1">
            {link ? (
              <a href={link} target="_blank" rel="noopener noreferrer" onClick={openResource} className="hover:text-blue-700 hover:underline">
                {resource.title}
              </a>
            ) : (
              resource.title
            )}
          </h3>
          <span className="ml-2 px-2 py-1 text-xs font-medium rounded-full bg-blue-100 text-blue-800 capitalize">
            {resource.type}
          </span>
        </div>
        
        {resource.description && (
          <p className="text-sm text-gray-600 line-clamp-2 mb-3">{resource.description}</p>
        )}
        
        <div className="flex items-center justify-between text-sm text-gray-500 mb-3">
          <span className="font-medium">{resource.subject}</span>
          <span className="capitalize">{resource.level}</span>
        </div>
        
        {resource.author && <p className="text-sm text-gray-500 mb-3">By {resource.author}</p>}
        
        <div className="flex items-center justify-between pt-3 border-t border-gray-100">
          <div className="flex items-center space-x-3 text-xs text-gray-500">
            <div className="flex items-center">
              <StarIcon className="h-4 w-4 text-yellow-400 mr-1" />
              <span>{resource.averageRating.toFixed(1)}</span>
            </div>
            <div className="flex items-center">
              <EyeIcon className="h-4 w-4 mr-1" />
              <span>{resource.views}</span>
            </div>
            <div className="flex items-center">
              <ArrowDownTrayIcon className="h-4 w-4 mr-1" />
              <span>{resource.downloads}</span>
            </div>
          </div>
          {link ? (
            <a
              href={link}
              target="_blank"
              rel="noopener noreferrer"
              onClick={openResource}
              className="inline-flex items-center px-3 py-1.5 text-sm font-medium rounded-lg bg-blue-600 text-white hover:bg-blue-700"
            >
              Open
            </a>
          ) : (
            <span className="text-xs text-gray-400">No link</span>
          )}
        </div>
      </div>
    </motion.div>
    );
  };

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold text-gray-900">Resources</h1>
          <p className="text-gray-600 mt-1">Browse study materials and learning resources</p>
        </div>
        <Button leftIcon={<PlusIcon className="h-4 w-4" />} onClick={() => setShowCreateModal(true)}>
          Add Resource
        </Button>
      </div>

      <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-4">
        <form onSubmit={handleSearch} className="flex gap-3">
          <div className="flex-1">
            <div className="relative">
              <MagnifyingGlassIcon className="absolute left-3 top-1/2 transform -translate-y-1/2 h-5 w-5 text-gray-400" />
              <input
                type="text"
                placeholder="Search resources..."
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
                className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
              />
            </div>
          </div>
          <Button type="submit">Search</Button>
          <Button type="button" variant="outline" leftIcon={<FunnelIcon className="h-4 w-4" />} onClick={() => setShowFilters(!showFilters)}>
            Filters
          </Button>
        </form>

        {showFilters && (
          <motion.div initial={{ height: 0, opacity: 0 }} animate={{ height: 'auto', opacity: 1 }} className="mt-4 pt-4 border-t border-gray-200 grid grid-cols-1 md:grid-cols-4 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">Type</label>
              <select value={filters.type} onChange={(e) => handleFilterChange('type', e.target.value)} className="w-full border border-gray-300 rounded-lg px-3 py-2">
                {resourceTypes.map(type => <option key={type.value} value={type.value}>{type.label}</option>)}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">Level</label>
              <select value={filters.level} onChange={(e) => handleFilterChange('level', e.target.value)} className="w-full border border-gray-300 rounded-lg px-3 py-2">
                <option value="">All Levels</option>
                {levels.map(level => <option key={level} value={level} className="capitalize">{level}</option>)}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">Subject</label>
              <input type="text" value={filters.subject} onChange={(e) => handleFilterChange('subject', e.target.value)} placeholder="e.g., Mathematics" className="w-full border border-gray-300 rounded-lg px-3 py-2" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">Sort By</label>
              <select value={filters.sort} onChange={(e) => handleFilterChange('sort', e.target.value)} className="w-full border border-gray-300 rounded-lg px-3 py-2">
                <option value="-createdAt">Newest First</option>
                <option value="createdAt">Oldest First</option>
                <option value="-averageRating">Highest Rated</option>
                <option value="-views">Most Viewed</option>
                <option value="-downloads">Most Downloaded</option>
              </select>
            </div>
          </motion.div>
        )}
      </div>

      {showCreateModal && (
        <AddResourceForm
          onClose={() => setShowCreateModal(false)}
          onSaved={() => {
            setShowCreateModal(false);
            setPage(1);
            loadResources();
          }}
        />
      )}

      {error && <div className="bg-red-50 border border-red-200 text-red-800 rounded-lg p-4">{error}</div>}

      {loading ? (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6">
          {[...Array(8)].map((_, i) => <div key={i} className="bg-gray-100 rounded-lg h-96 animate-pulse" />)}
        </div>
      ) : resources.length === 0 ? (
        <div className="text-center py-12">
          <BookOpenIcon className="h-16 w-16 text-gray-400 mx-auto mb-4" />
          <h3 className="text-lg font-medium text-gray-900 mb-2">No resources found</h3>
          <p className="text-gray-600">Try adjusting your search or filters</p>
        </div>
      ) : (
        <>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6">
            {resources.map((resource) => <ResourceCard key={resource._id} resource={resource} />)}
          </div>
          {totalPages > 1 && (
            <div className="flex items-center justify-center space-x-2">
              <Button variant="outline" disabled={page === 1} onClick={() => setPage(p => Math.max(1, p - 1))}>Previous</Button>
              <span className="text-sm text-gray-600">Page {page} of {totalPages}</span>
              <Button variant="outline" disabled={page === totalPages} onClick={() => setPage(p => Math.min(totalPages, p + 1))}>Next</Button>
            </div>
          )}
        </>
      )}
    </div>
  );
};

export default ResourcesPage;
