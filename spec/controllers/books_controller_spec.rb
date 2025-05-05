# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BooksController, type: :controller do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:book) { create(:book, owner: user) }
  let(:public_book) { create(:book, :public, owner: other_user) }
  let(:private_book) { create(:book, owner: other_user) }
  let(:valid_attributes) { { title: 'New Book', description: 'Book description', is_public: false } }
  let(:invalid_attributes) { { title: '', description: 'Book description' } }
  
  before do
    # Mock BookService for create, update, and delete actions
    @book_service_mock = instance_double(BookService)
    allow(BookService).to receive(:new).and_return(@book_service_mock)
  end
  
  describe 'GET #index' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        get :index
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is signed in' do
      before { sign_in user }
      
      it 'assigns @owned_books' do
        owned_books = create_list(:book, 3, owner: user)
        get :index
        expect(assigns(:owned_books)).to match_array(owned_books)
      end
      
      it 'assigns @accessible_books' do
        accessible_book = create(:book, owner: other_user)
        create(:book_access, book: accessible_book, user: user)
        
        get :index
        expect(assigns(:accessible_books)).to include(accessible_book)
      end
      
      it 'renders the index template' do
        get :index
        expect(response).to render_template(:index)
      end
    end
  end
  
  describe 'GET #show' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        get :show, params: { id: book.id }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before { sign_in user }
      
      it 'assigns @book' do
        get :show, params: { id: book.id }
        expect(assigns(:book)).to eq(book)
      end
      
      it 'assigns @chapters' do
        chapters = create_list(:chapter, 3, book: book)
        get :show, params: { id: book.id }
        expect(assigns(:chapters)).to match_array(chapters)
      end
      
      it 'assigns @markdown_service' do
        get :show, params: { id: book.id }
        expect(assigns(:markdown_service)).to be_a(MarkdownService)
      end
      
      it 'renders the show template' do
        get :show, params: { id: book.id }
        expect(response).to render_template(:show)
      end
    end
    
    context 'when user has access to the book' do
      before do
        sign_in other_user
        create(:book_access, book: book, user: other_user)
      end
      
      it 'allows access to the book' do
        get :show, params: { id: book.id }
        expect(response).to be_successful
      end
    end
    
    context 'when book is public' do
      before { sign_in other_user }
      
      it 'allows access to the book' do
        get :show, params: { id: public_book.id }
        expect(response).to be_successful
      end
    end
    
    context 'when user does not have access to the book' do
      before { sign_in other_user }
      
      it 'raises an authorization error' do
        expect {
          get :show, params: { id: book.id }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
  
  describe 'GET #new' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        get :new
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is signed in' do
      before { sign_in user }
      
      it 'assigns a new book to @book' do
        get :new
        expect(assigns(:book)).to be_a_new(Book)
      end
      
      it 'renders the new template' do
        get :new
        expect(response).to render_template(:new)
      end
    end
  end
  
  describe 'POST #create' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        post :create, params: { book: valid_attributes }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is signed in' do
      before { sign_in user }
      
      context 'with valid params' do
        before do
          allow(@book_service_mock).to receive(:create_book).and_return(book)
        end
        
        it 'creates a new book' do
          expect(@book_service_mock).to receive(:create_book).with(valid_attributes, user)
          post :create, params: { book: valid_attributes }
        end
        
        it 'redirects to the created book' do
          post :create, params: { book: valid_attributes }
          expect(response).to redirect_to(book)
        end
        
        it 'sets a success notice' do
          post :create, params: { book: valid_attributes }
          expect(flash[:notice]).to eq('Book was successfully created.')
        end
      end
      
      context 'with invalid params' do
        before do
          allow(@book_service_mock).to receive(:create_book).and_return(nil)
        end
        
        it 'assigns a newly created but unsaved book as @book' do
          post :create, params: { book: invalid_attributes }
          expect(assigns(:book)).to be_nil
        end
        
        it 'renders the new template' do
          post :create, params: { book: invalid_attributes }
          expect(response).to render_template(:new)
        end
      end
    end
  end
  
  describe 'GET #edit' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        get :edit, params: { id: book.id }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before { sign_in user }
      
      it 'assigns the requested book as @book' do
        get :edit, params: { id: book.id }
        expect(assigns(:book)).to eq(book)
      end
      
      it 'renders the edit template' do
        get :edit, params: { id: book.id }
        expect(response).to render_template(:edit)
      end
    end
    
    context 'when user has editor access to the book' do
      before do
        sign_in other_user
        create(:book_access, book: book, user: other_user, role: :editor)
      end
      
      it 'allows access to edit the book' do
        get :edit, params: { id: book.id }
        expect(response).to be_successful
      end
    end
    
    context 'when user has reader access to the book' do
      before do
        sign_in other_user
        create(:book_access, book: book, user: other_user, role: :reader)
      end
      
      it 'raises an authorization error' do
        expect {
          get :edit, params: { id: book.id }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
  
  describe 'PUT #update' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        put :update, params: { id: book.id, book: valid_attributes }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner or editor' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:update_book).and_return(true)
      end
      
      context 'with valid params' do
        it 'updates the requested book' do
          expect(@book_service_mock).to receive(:update_book).with(book, valid_attributes, user)
          put :update, params: { id: book.id, book: valid_attributes }
        end
        
        it 'redirects to the book' do
          put :update, params: { id: book.id, book: valid_attributes }
          expect(response).to redirect_to(book)
        end
        
        it 'sets a success notice' do
          put :update, params: { id: book.id, book: valid_attributes }
          expect(flash[:notice]).to eq('Book was successfully updated.')
        end
      end
      
      context 'with invalid params' do
        before do
          allow(@book_service_mock).to receive(:update_book).and_return(false)
        end
        
        it 'assigns the book as @book' do
          put :update, params: { id: book.id, book: invalid_attributes }
          expect(assigns(:book)).to eq(book)
        end
        
        it 'renders the edit template' do
          put :update, params: { id: book.id, book: invalid_attributes }
          expect(response).to render_template(:edit)
        end
      end
    end
  end
  
  describe 'DELETE #destroy' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        delete :destroy, params: { id: book.id }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:delete_book).and_return(true)
      end
      
      it 'deletes the requested book' do
        expect(@book_service_mock).to receive(:delete_book).with(book, user)
        delete :destroy, params: { id: book.id }
      end
      
      it 'redirects to the books list' do
        delete :destroy, params: { id: book.id }
        expect(response).to redirect_to(books_path)
      end
      
      it 'sets a success notice' do
        delete :destroy, params: { id: book.id }
        expect(flash[:notice]).to eq('Book was successfully deleted.')
      end
    end
    
    context 'when deletion fails' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:delete_book).and_return(false)
      end
      
      it 'redirects to the book' do
        delete :destroy, params: { id: book.id }
        expect(response).to redirect_to(book)
      end
      
      it 'sets an alert' do
        delete :destroy, params: { id: book.id }
        expect(flash[:alert]).to eq('Failed to delete book.')
      end
    end
    
    context 'when user is not the book owner' do
      before { sign_in other_user }
      
      it 'raises an authorization error' do
        expect {
          delete :destroy, params: { id: book.id }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
  
  describe 'GET #access_control' do
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        get :access_control, params: { id: book.id }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before { sign_in user }
      
      it 'assigns the requested book as @book' do
        get :access_control, params: { id: book.id }
        expect(assigns(:book)).to eq(book)
      end
      
      it 'assigns book_accesses as @book_accesses' do
        accesses = create_list(:book_access, 3, book: book)
        get :access_control, params: { id: book.id }
        expect(assigns(:book_accesses)).to match_array(accesses)
      end
      
      it 'assigns users without access as @users' do
        get :access_control, params: { id: book.id }
        expect(assigns(:users)).to include(other_user)
        expect(assigns(:users)).not_to include(user) # Owner should not be in the list
      end
      
      it 'renders the access_control template' do
        get :access_control, params: { id: book.id }
        expect(response).to render_template(:access_control)
      end
    end
    
    context 'when user is not the book owner' do
      before { sign_in other_user }
      
      it 'raises an authorization error' do
        expect {
          get :access_control, params: { id: book.id }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
  
  describe 'POST #grant_access' do
    let(:target_user) { create(:user) }
    
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:grant_access).and_return(true)
      end
      
      it 'grants access to the specified user' do
        expect(@book_service_mock).to receive(:grant_access).with(book, target_user, 'reader', user)
        post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
      end
      
      it 'redirects to the access control page' do
        post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
        expect(response).to redirect_to(access_control_book_path(book))
      end
      
      it 'sets a success notice' do
        post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
        expect(flash[:notice]).to eq("Access granted to #{target_user.username}.")
      end
    end
    
    context 'when granting access fails' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:grant_access).and_return(false)
      end
      
      it 'redirects to the access control page' do
        post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
        expect(response).to redirect_to(access_control_book_path(book))
      end
      
      it 'sets an alert' do
        post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
        expect(flash[:alert]).to eq('Failed to grant access.')
      end
    end
    
    context 'when user is not the book owner' do
      before { sign_in other_user }
      
      it 'raises an authorization error' do
        expect {
          post :grant_access, params: { book_id: book.id, user_id: target_user.id, role: 'reader' }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
  
  describe 'DELETE #revoke_access' do
    let(:target_user) { create(:user) }
    let!(:book_access) { create(:book_access, book: book, user: target_user) }
    
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:revoke_access).and_return(true)
      end
      
      it 'revokes access from the specified user' do
        expect(@book_service_mock).to receive(:revoke_access).with(book, target_user, user)
        delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
      end
      
      it 'redirects to the access control page' do
        delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
        expect(response).to redirect_to(access_control_book_path(book))
      end
      
      it 'sets a success notice' do
        delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
        expect(flash[:notice]).to eq("Access revoked from #{target_user.username}.")
      end
    end
    
    context 'when revoking access fails' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:revoke_access).and_return(false)
      end
      
      it 'redirects to the access control page' do
        delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
        expect(response).to redirect_to(access_control_book_path(book))
      end
      
      it 'sets an alert' do
        delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
        expect(flash[:alert]).to eq('Failed to revoke access.')
      end
    end
    
    context 'when user is not the book owner' do
      before { sign_in other_user }
      
      it 'raises an authorization error' do
        expect {
          delete :revoke_access, params: { book_id: book.id, user_id: target_user.id }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
  
  describe 'PUT #change_access' do
    let(:target_user) { create(:user) }
    let!(:book_access) { create(:book_access, book: book, user: target_user, role: :reader) }
    
    context 'when user is not signed in' do
      it 'redirects to sign in page' do
        put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
    
    context 'when user is the book owner' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:change_access_role).and_return(true)
      end
      
      it 'changes the access role for the specified user' do
        expect(@book_service_mock).to receive(:change_access_role).with(book, target_user, 'editor', user)
        put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
      end
      
      it 'redirects to the access control page' do
        put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
        expect(response).to redirect_to(access_control_book_path(book))
      end
      
      it 'sets a success notice' do
        put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
        expect(flash[:notice]).to eq("Access role changed for #{target_user.username}.")
      end
    end
    
    context 'when changing access fails' do
      before do
        sign_in user
        allow(@book_service_mock).to receive(:change_access_role).and_return(false)
      end
      
      it 'redirects to the access control page' do
        put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
        expect(response).to redirect_to(access_control_book_path(book))
      end
      
      it 'sets an alert' do
        put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
        expect(flash[:alert]).to eq('Failed to change access role.')
      end
    end
    
    context 'when user is not the book owner' do
      before { sign_in other_user }
      
      it 'raises an authorization error' do
        expect {
          put :change_access, params: { book_id: book.id, user_id: target_user.id, role: 'editor' }
        }.to raise_error(ActionController::RoutingError)
      end
    end
  end
end